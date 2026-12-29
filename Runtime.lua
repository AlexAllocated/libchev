-- SPDX-License-Identifier: MIT
-- Host supplies a clock and one wakeup. Nothing here reads WoW or global addon state.
local _, ns = ...
local Lib = ns.LibChev
local Runtime, Scope = {}, {}
Runtime.__index, Scope.__index = Runtime, Scope
local function earlier(a,b)
    if a.at~=b.at then return a.at<b.at end
    if a.priority~=b.priority then return a.priority<b.priority end
    return a.sequence<b.sequence
end

-- Indexed priority queue. Rescheduling or cancelling never leaves an idle tombstone.
local function place(heap,i,job)
    while i > 1 do
        local p = math.floor(i/2)
        if not earlier(job,heap[p]) then break end
        heap[i],heap[p].index = heap[p],i
        i = p
    end
    while i*2 <= #heap do
        local c = i*2
        if heap[c+1] and earlier(heap[c+1],heap[c]) then c=c+1 end
        if not earlier(heap[c],job) then break end
        heap[i],heap[c].index = heap[c],i
        i = c
    end
    heap[i],job.index = job,i
end

local function remove(heap,job)
    local i,last=job.index,heap[#heap]
    heap[#heap],job.index=nil,nil
    if last~=job then place(heap,i,last) end
end

function Runtime:NextDue()
    local job=self.heap[1]
    return job and job.at
end

local function wake(rt)
    if rt.running or rt.stopped or rt.depth>0 then return end
    local at=rt:NextDue()
    if rt.armed~=at then
        rt.armed=at
        if rt.policy.wake then rt.policy.wake(at) end
    end
end

function Scope:Pending(key)
    return self.jobs[key]~=nil
end

function Scope:Cancel(key)
    local job=self.jobs[key]
    if not job then return false end
    self.jobs[key]=nil
    if job.index then remove(self.runtime.heap,job) end
    wake(self.runtime)
    return true
end

function Scope:At(key,at,run,replace,priority)
    local rt=self.runtime
    if rt.stopped then return false end
    assert(type(at)=="number" and at==at and math.abs(at)<math.huge and type(run)=="function")
    -- Zero means immediate. Retain its real age across frames so a stream
    -- of fresh notifications cannot always precede overdue deadlines.
    if at==0 then at=rt.batchTime or rt.policy.now() end
    local job=self.jobs[key]
    if job then
        self.metrics.merged=self.metrics.merged+1
        if not replace and job.at<=at then return false end
    else
        job={owner=self,key=key,priority=priority or 0}
        self.jobs[key]=job
    end
    rt.sequence=rt.sequence+1
    job.at,job.run,job.sequence=at,run,rt.sequence
    place(rt.heap,job.index or #rt.heap+1,job)
    wake(rt)
    return true
end

function Scope:After(key,seconds,run)
    return self:At(key,self.runtime.policy.now()+seconds,run,true)
end

function Scope:Own(cleanup)
    assert(type(cleanup)=="function" and not self.runtime.stopped)
    self.cleanups[#self.cleanups+1]=cleanup
end

local function input(scope,name)
    assert(scope.name==name or scope.depends[name],"undeclared dependency "..scope.name.." -> "..name)
    return assert(scope.runtime.features[name],name)
end

-- Consumers only receive the computed projection. The backing value belongs to the writer.
function Scope:Store(topic,initial)
    assert(not self.reads[topic],"duplicate store "..topic)
    local value=initial
    self.reads[topic]=function() return value end
    return function(nextValue)
        if value==nextValue or self.runtime.stopped then return false end
        value=nextValue
        self:Changed(topic)
        return true
    end
end

function Scope:Select(source,topic,project)
    local owner=input(self,source)
    local revision,value
    return function()
        local current=owner.revisions[topic] or 0
        if revision~=current then
            local read=owner.reads[topic]
            if project then local sourceValue; if read then sourceValue=read() end; value=project(sourceValue)
            else value=assert(read,"missing projection "..topic)() end
            revision=current
        end
        return value
    end
end

function Scope:On(source,topic,fn)
    local owner=input(self,source)
    local list=owner.listeners[topic]
    if not list then list={}; owner.listeners[topic]=list end
    for _,entry in ipairs(list) do
        assert(entry.owner~=self or entry.fn~=fn,"duplicate subscription")
    end
    list[#list+1]={owner=self,fn=fn}
end

function Scope:Changed(topic)
    local rt=self.runtime
    if rt.stopped then return end
    Lib.Advance(self.revisions,topic)
    local list=self.listeners[topic]
    if not list then return end
    rt.depth=rt.depth+1
    for i=1,#list do
        local sub=list[i]
        -- Carry the originating notification chain across drains. Two listeners
        -- can otherwise bounce a change back and forth once per frame forever.
        local origin=rt.notification
        while origin and origin.key~=sub do origin=origin.parent end
        if not origin then
            local queued=sub.owner:At(sub,0,sub.fn,false,sub.owner.rank)
            if queued or not rt.notification then
                local job=sub.owner.jobs[sub]
                job.notification,job.parent=true,rt.notification
            end
        end
    end
    rt.depth=rt.depth-1
    wake(rt)
end

function Runtime:Batch(fn,...)
    local previous=self.batchTime
    self.batchTime=previous or self.policy.now()
    self.depth=self.depth+1
    local ok,err=pcall(fn,...)
    self.batchTime=previous
    self.depth=self.depth-1
    wake(self)
    if not ok then error(err,0) end
end

local function execute(rt,job,now)
    local scope=job.owner
    scope.jobs[job.key]=nil
    local metrics,profile=scope.metrics,rt.policy.profile
    local before=profile and profile()
    rt.notification=job.notification and job or nil
    local ok,err=pcall(job.run,scope,now)
    rt.notification=nil
    metrics.calls=metrics.calls+1
    if before then
        local duration=math.max(0,profile()-before)
        metrics.ms=metrics.ms+duration
        metrics.peak=math.max(metrics.peak,duration)
    end
    if not ok then
        metrics.failures=metrics.failures+1
        if rt.policy.error then pcall(rt.policy.error,scope.name,err,job.key)
        else return err end
    end
end

-- New immediate effects wait for the next drain. Older due work cannot be
-- starved by self-scheduling callbacks or by repeated signals.
function Runtime:Flush(now)
    if self.stopped or self.running or self.depth>0 then return end
    now=now or self.policy.now()
    self.running,self.armed=true,false
    local profile=self.policy.profile
    local started=profile and profile()
    local limit=self.sequence
    local held=self.held
    local count=0
    while not self.stopped do
        local job=self.heap[1]
        if not job or job.at>now then break end
        remove(self.heap,job)
        if job.sequence>limit then
            held[#held+1]=job
        else
            local failure=execute(self,job,now)
            if failure then self.failure=failure; break end
            count=count+1
            if count>=self.maxJobs or (started and profile()-started>=self.budget) then
                self.yields=self.yields+1
                break
            end
        end
    end
    for i=#held,1,-1 do
        local job=held[i]
        if not self.stopped and job.owner.jobs[job.key]==job and not job.index then
            place(self.heap,#self.heap+1,job)
        end
        held[i]=nil
    end
    self.running=false
    wake(self)
    if self.failure then local err=self.failure; self.failure=nil; error(err,0) end
    return count
end

-- Only aggregate counters for statically registered feature names.
function Runtime:Metrics(target,prefix,format)
    for _,scope in ipairs(self.order) do
        for key,value in pairs(scope.metrics) do
            if type(value)=="number" then
                target[prefix..scope.name.."."..key]=format(value)
            end
        end
    end
    return target
end

function Runtime:Stop()
    if self.stopped then return end
    self.stopped=true
    if self.policy.wake and self.armed then self.policy.wake(nil) end
    self.heap={}
    for i=#self.order,1,-1 do
        local scope=self.order[i]
        scope.jobs,scope.listeners={},{}
        for j=#scope.cleanups,1,-1 do
            local ok,err=pcall(scope.cleanups[j])
            if not ok and self.policy.error then pcall(self.policy.error,scope.name,err,"stop") end
        end
        scope.cleanups={}
    end
end

function Lib.NewRuntime(policy,definitions,host)
    assert(type(policy.now)=="function","missing runtime clock")
    local rt=setmetatable({policy=policy,features={},order={},heap={},held={},depth=1,
        sequence=0,yields=0,budget=policy.budget or 2,maxJobs=policy.maxJobs or 256},Runtime)
    local pending={}
    for _,spec in ipairs(definitions) do
        assert(not pending[spec.name] and type(spec.start)=="function","invalid or duplicate feature "..spec.name)
        pending[spec.name]=spec
    end
    local function visit(name)
        if rt.features[name] then return end
        local spec=assert(pending[name],"cyclic or missing dependency "..name)
        pending[name]=nil
        local deps={}
        for _,dep in ipairs(spec.depends) do visit(dep); deps[dep]=true end
        local scope=setmetatable({runtime=rt,name=name,rank=#rt.order+1,depends=deps,reads={},revisions={},listeners={},
            jobs={},cleanups={},metrics={calls=0,merged=0,failures=0,ms=0,peak=0}},Scope)
        rt.features[name]=scope
        rt.order[#rt.order+1]=scope
    end
    for _,spec in ipairs(definitions) do visit(spec.name) end
    local specs={}
    for _,spec in ipairs(definitions) do specs[spec.name]=spec end
    for _,scope in ipairs(rt.order) do
        local ok,err=pcall(specs[scope.name].start,scope,host)
        if not ok then rt:Stop(); error(err,0) end
    end
    rt.depth=0
    wake(rt)
    return rt
end
