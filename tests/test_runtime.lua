local ns={}
assert(loadfile("libchev.lua"))("test",ns)
assert(loadfile("Runtime.lua"))("test",ns)
local new=ns.LibChev.NewRuntime
local now,armed,changes,calculations,closed=0,nil,0,0,""
local policy={now=function() return now end,wake=function(time) armed=time end}
local set,read
local definitions={
    {name="View",depends={"Data"},start=function(f)
        read=f:Select("Data","value",function(x) calculations=calculations+1; return x end)
        local function repaint() changes=changes+1; assert(read()==3) end
        f:On("Data","value",repaint)
        assert(not pcall(f.On,f,"Data","value",repaint))
        f:Own(function() closed=closed.."V" end)
    end},
    {name="Data",depends={},start=function(f)
        set=f:Store("value",false)
        f:Own(function() closed=closed.."D" end)
    end}
}
local rt=new(policy,definitions)
assert(read()==false and read()==false and calculations==1)
rt:Batch(function() set(2); set(3); assert(not set(3)) end)
assert(armed==0 and rt:Flush()==1 and changes==1 and calculations==2 and not armed)
local d=rt.features.Data
assert(not pcall(d.Select,d,"View","x"))
local count=0
local function repeatOnce(f)
    count=count+1
    if count==1 then f:After("a",0,repeatOnce); assert(not rt:Flush()) end
end
d:At("a",10,repeatOnce); d:At("a",4,repeatOnce); d:At("a",9,error)
d:At("b",2,error); assert(armed==2); d:Cancel("b"); assert(armed==4)
now=4; assert(rt:Flush()==1 and count==1); assert(rt:Flush()==1 and count==2 and not armed)
now=0
local fired={}
for i=1,1000 do
    local id=i
    d:At(i,i%51,function() fired[id]=true end)
    if i%2==0 then d:Cancel(i) end
end
for i=0,50 do
    rt:Flush(i)
    for j=1,1000 do assert((fired[j]==true)==(j%2==1 and j%51<=i)) end
end
d:After("a",1,error)
rt:Stop(); rt:Stop(); assert(closed=="VD" and not armed and not set(4))
assert(not pcall(new,policy,{{name="X",depends={"X"},start=error}}))
local a=new(policy,definitions)
local first=set
local b=new(policy,definitions)
assert(first(3) and not b:NextDue() and read()==false)
a:Stop(); b:Stop()
local n=0
local bad=new({now=policy.now,maxJobs=1,error=function() n=n+1 end},definitions)
bad.features.Data:After(1,0,error); bad.features.Data:After(2,0,error)
assert(bad:Flush()==1 and n==1); assert(bad:Flush()==1 and n==2)
print("Runtime dependency order, selectors, isolation, deadlines, reentrancy, failure containment and cleanup passed")
local notified=""
local batch=new(policy,{
    {name="Consumer",depends={"Source"},start=function(f)
        f:On("Consumer","paint",function() notified=notified.."C"; f:Changed("paint") end)
    end},
    {name="Source",depends={},start=function(f)
        f:On("Source","input",function() notified=notified.."S" end)
    end}
})
batch:Batch(function()
    batch.features.Consumer:Changed("paint")
    batch.features.Source:Changed("input")
end)
assert(batch:Flush()==2 and notified=="SC" and not batch:NextDue())
assert(batch:Metrics({},"f.",tostring)["f.Source.calls"]=="1")
local source=batch.features.Source
source:After("pending",1,error)
assert(source:Pending("pending"))
batch:Stop()
assert(not source:Pending("pending"))
-- A cycle spanning multiple listeners and multiple scheduler turns must settle.
local events={}
local loop=new(policy,{{name="Toggle",depends={},start=function(f)
    f:On("Toggle","first",function() events[#events+1]=1; f:Changed("second") end)
    f:On("Toggle","second",function() events[#events+1]=2; f:Changed("first") end)
end}})
for i=1,2 do
    loop.features.Toggle:Changed("first")
    assert(loop:Flush()==1 and loop:Flush()==1 and not loop:NextDue())
end
assert(table.concat(events)=="1212")
loop:Stop()

-- Input from outside the drain must share the budget with older deadlines.
local spent,due=0,0
now=1
local busy=new({now=policy.now,budget=2,profile=function() return spent end},
    {{name="Input",depends={},start=function() end}})
local input=busy.features.Input
input:At("due",1,function() due=due+1 end)
for i=1,600 do
    input:At("new",0,function() spent=spent+2.1 end)
    busy:Flush()
    now=now+1/60
end
assert(due==1 and not busy:NextDue())
assert(not pcall(busy.Batch,busy,error,"test") and busy.batchTime==nil)
busy:Stop()
