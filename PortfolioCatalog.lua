-- SPDX-License-Identifier: MIT
-- Each embed has a private catalog. Only the active locale's articles are built.
local _, ns = ...
local Lib = ns.LibChev
local catalog = {
	{ id="QuestTogether", tag="quests", color={1,.79,.34}, poster="QuestPoster", duration="1:31", ratio=16/9,
		icons={133473,134939,134269,134400,132333} },
	{ id="chocolatebars", tag="actions", color={1,.64,.55}, poster="BarPoster", duration="0:51", ratio=4/3,
		icons={135915,132115,136116,134939,133971} },
	{ id="NoPoizen", tag="alerts", color={.64,.89,.48}, icons={132273,132290,132222,134400,136243} },
}
local locales = {}
-- A tagline and a lead, then pairs of section headings and body copy.
locales.enUS = function()
return {
	here="Opened here", browse="Explore Chev’s addons, watch demos and get CurseForge links.",
	quests={"Party questing","Find out who still needs the quest before your party pulls the boss.",
	"Compare quest logs","Open the Party Quest Log with /questtogether pql. Compare quests side by side, filter for quests you’re missing and share eligible ones with your group.",
	"See who’s ready","Hover over a tracked quest to see each player’s objectives. Pick a focus to keep that quest on screen while you play. The tracker also works with FlareUI.",
	"Find questing partners","Mark yourself as looking for a group or look for players on the map. Check what they want to do and invite them. You control who sees your location.",
	"Let progress speak for itself","See objectives, loot and turn-ins in bubbles or a separate chat log. Choose which events to announce and whose updates you want to see.",
	"Bring your party","Ask your friends to install QuestTogether for full comparisons. Open /questtogether to adjust sharing, map visibility and the look of your windows."},
	actions={"Action bars","See a spell and know where to reach. Your action bars follow the shape of the devices you play with.",
	"Set up your first keys","Open /chocolatebars outside combat. Drag a heal onto F, then hold Shift and drop an interrupt onto the same key. Movement stays available on the base layer.",
	"Build your own layout","Use the full keyboard or either half. Add a mouse or a Tartarus keypad and position each device separately. Snap bars together to keep rows aligned.",
	"Switch with your character","See cooldowns and availability on the keys themselves. Change forms or stances and the bar follows you. Override only the keys that should change.",
	"Choose a spell rank","Where spell ranks exist, right-click a ranked spell to cast once or pin a rank. Scroll over its icon to adjust it. Return to the top rank for automatic upgrades.",
	"Pick a flavor","Try a different wrapper, change labels and adjust feedback. QuestTogether can match your selected flavor when both addons are loaded."},
	alerts={"Poisons & ammo","Spot a bare blade or an empty quiver before the next pull. The reminder disappears when you’re ready.",
	"Check both weapons","On Forever and weapon-based Classic clients, Rogues see which hand needs poison. Other weapon coatings don’t count. Each hand clears separately.",
	"Track poison categories","On Retail and Mists, watch learned lethal and non-lethal poisons instead. Retail also accounts for Dragon-Tempered Blades.",
	"Pack the right ammunition","On clients with ammunition, Hunters get a warning for missing, empty or incompatible ammo. Equip arrows for a bow or crossbow and bullets for a gun. Spares in bags don’t count.",
	"Keep the reminder out of the way","Use /nopoizen edit to preview, move and scale the reminder. Save a position for each character. Unreadable game data won’t trigger a false warning.",
	"Decide what you hear","Use /nopoizen presets for a quick setup or tune the warning and restored sounds separately. Choose the visual-only preset to play in silence."},
}
end
locales.deDE = function()
return {
	here="Hier geöffnet", browse="Entdecke Chevs Addons mit Videos und Links zu CurseForge.",
	quests={"Gruppenquests","Sieh vor dem Kampf, wem die Quest für den Boss noch fehlt.",
	"Questlogs vergleichen","Öffne mit /questtogether pql das Gruppenquestlog. Filtere nach fehlenden Quests und teile geeignete Quests mit der Gruppe.",
	"Fortschritt im Blick","Zeige auf eine verfolgte Quest, um die Ziele aller Spieler zu sehen. Fixiere eine Quest dauerhaft. Das klappt auch mit FlareUI.",
	"Mitspieler finden","Zeige auf der Karte, dass du Mitspieler suchst, oder lade andere ein. Du bestimmst, wer deinen Standort sieht.",
	"Weniger nachfragen","Lies Fortschritte, Beute und abgegebene Quests in Sprechblasen oder im eigenen Chatprotokoll. Wähle aus, was du teilst und von wem du Meldungen siehst.",
	"Gemeinsam starten","Für den vollen Vergleich brauchen deine Freunde ebenfalls QuestTogether. Mit /questtogether passt du Freigaben, Karte und Fenster an."},
	actions={"Aktionsleisten","Deine Tasten liegen auf dem Bildschirm genauso wie unter deinen Fingern.",
	"Erste Tasten belegen","Öffne außerhalb des Kampfes /chocolatebars. Ziehe eine Heilung auf F und mit gedrückter Umschalttaste eine Unterbrechung auf dieselbe Taste. Bewegungstasten bleiben frei.",
	"Layout gestalten","Nutze die ganze Tastatur oder eine Hälfte. Ergänze Maus und Tartarus und docke die Leisten aneinander an.",
	"Gestalten wechseln","Abklingzeiten und Verfügbarkeit stehen auf den Tasten. Bei Gestalt- und Haltungswechseln änderst du nur die nötigen Belegungen.",
	"Zauberrang wählen","Bei Zaubern mit Rängen kannst du per Rechtsklick einmalig einen Rang wirken oder ihn festlegen. Das Mausrad wechselt den Rang. Der höchste aktiviert automatische Verbesserungen.",
	"Geschmack wählen","Passe Verpackung, Beschriftung und Effekte an. Wenn beide Addons geladen sind, kann QuestTogether denselben Stil übernehmen."},
	alerts={"Gifte und Munition","Entdecke fehlendes Gift und leere Köcher vor dem Kampf. Sobald alles bereit ist, verschwindet der Hinweis.",
	"Beide Waffen prüfen","Auf Forever und klassischen Clients mit Waffengiften sehen Schurken, welcher Hand Gift fehlt. Andere Beschichtungen zählen nicht.",
	"Giftarten überwachen","Auf Retail und Mists zählen erlernte tödliche und nicht tödliche Gifte. Auf Retail wird auch Dragon-Tempered Blades berücksichtigt.",
	"Munition ausrüsten","Jäger erhalten bei fehlender, leerer oder falscher Munition eine Warnung. Pfeile für Bögen und Armbrüste, Kugeln für Schusswaffen. Vorräte im Beutel reichen nicht.",
	"Anzeige platzieren","Mit /nopoizen edit verschiebst und skalierst du die Vorschau pro Charakter. Fehlende Spieldaten lösen keinen Fehlalarm aus.",
	"Ton einstellen","Wähle mit /nopoizen presets eine Vorlage. Stelle Warn- und Bestätigungston getrennt ein oder nutze nur die Anzeige."},
}
end
locales.esES = function()
return {
	here="Abierto desde aquí", browse="Descubre los addons de Chev, sus vídeos y los enlaces de CurseForge.",
	quests={"Misiones en grupo","Antes de atacar al jefe, comprueba si a alguien le falta la misión.",
	"Compara registros","Abre el registro de grupo con /questtogether pql. Filtra las misiones que te faltan y comparte con el grupo las que lo permitan.",
	"Consulta los objetivos","Pasa el ratón sobre una misión en seguimiento para ver el progreso de cada jugador. Fija una misión para tenerla a la vista. También funciona con FlareUI.",
	"Busca compañeros","Indica que buscas grupo o invita a otros jugadores desde el mapa. Tú decides quién puede ver tu ubicación.",
	"Comparte los avances","Consulta objetivos, botín y entregas en bocadillos o en un registro aparte. Elige qué anunciar y de quién recibir avisos.",
	"Empieza en grupo","Para comparar todos los datos, tus amigos también necesitan QuestTogether. Con /questtogether ajustas qué compartes, el mapa y las ventanas."},
	actions={"Barras de acción","Ve dónde está cada hechizo en un diseño que reproduce tus teclas y botones.",
	"Asigna tus teclas","Abre /chocolatebars fuera de combate. Arrastra una cura a F y una interrupción a Mayús+F. Las teclas de movimiento conservan su función básica.",
	"Organiza tus barras","Usa el teclado completo o una mitad. Añade un ratón o un Tartarus, coloca cada dispositivo y encaja las barras para alinear las filas.",
	"Cambia de forma","Consulta tiempos de reutilización y disponibilidad en las teclas. Al cambiar de forma o actitud solo tienes que reasignar las que cambian.",
	"Elige un rango","Si el hechizo tiene rangos, haz clic derecho para lanzar uno una vez o fijarlo. Ajusta el rango con la rueda y vuelve al máximo para recuperar las mejoras automáticas.",
	"Elige un sabor","Personaliza envoltorios, etiquetas y efectos. Con los dos addons activos puedes aplicar el mismo estilo a QuestTogether."},
	alerts={"Venenos y munición","Detecta una hoja sin veneno o un carcaj vacío antes del combate. El aviso desaparece al corregirlo.",
	"Revisa ambas armas","En Forever y los clientes clásicos con venenos de arma, los pícaros ven en qué mano falta el veneno. Otros recubrimientos no cuentan.",
	"Tipos de veneno","En Retail y Mists se comprueban los venenos letales y no letales aprendidos. Retail también tiene en cuenta Dragon-Tempered Blades.",
	"Equipa la munición","Los cazadores reciben avisos si falta munición o es incompatible. Equipa flechas para arco o ballesta y balas para armas de fuego. No basta con llevarlas en la bolsa.",
	"Coloca el aviso","Con /nopoizen edit puedes mover y cambiar el tamaño del aviso por personaje. Los datos inaccesibles no activan falsas alarmas.",
	"Ajusta los sonidos","Elige un perfil con /nopoizen presets o ajusta por separado los sonidos de alerta y recuperación. También puedes usar solo avisos visuales."},
}
end
locales.frFR = function()
return {
	here="Ouvert depuis ici", browse="Découvrez les addons de Chev, leurs vidéos et leurs liens CurseForge.",
	quests={"Quêtes en groupe","Vérifiez que tout le monde a la quête avant d’attaquer le boss.",
	"Comparez les journaux","Ouvrez le journal de groupe avec /questtogether pql. Filtrez les quêtes qui vous manquent et partagez celles qui le permettent.",
	"Suivez les objectifs","Survolez une quête suivie pour voir les objectifs de chacun. Épinglez une quête pour la garder à l’écran. Fonctionne aussi avec FlareUI.",
	"Trouvez des partenaires","Signalez que vous cherchez un groupe ou invitez des joueurs depuis la carte. Vous choisissez qui voit votre position.",
	"Partagez vos progrès","Retrouvez objectifs, butin et quêtes rendues dans des bulles ou un journal séparé. Choisissez les annonces à envoyer et les joueurs à suivre.",
	"Partez ensemble","Pour profiter de la comparaison complète, vos amis doivent aussi installer QuestTogether. Réglez le partage, la carte et les fenêtres avec /questtogether."},
	actions={"Barres d’actions","Repérez vos sorts en un coup d’œil grâce à des barres qui reproduisent vos périphériques.",
	"Placez vos sorts","Ouvrez /chocolatebars hors combat. Glissez un soin sur F et une interruption sur Maj+F. Les touches de déplacement restent disponibles sur la couche de base.",
	"Composez votre interface","Utilisez le clavier entier ou une moitié. Ajoutez une souris ou un Tartarus, déplacez chaque périphérique et alignez les barres par aimantation.",
	"Changez de forme","Les touches affichent disponibilité et temps de recharge. Pour chaque forme ou posture, modifiez uniquement les touches qui changent.",
	"Choisissez le rang","Si le sort a plusieurs rangs, un clic droit permet un lancer unique ou le verrouillage du rang. Réglez-le à la molette et revenez au maximum pour les améliorations automatiques.",
	"Choisissez un parfum","Personnalisez emballage, libellés et effets. Si les deux addons sont chargés, QuestTogether peut reprendre le même style."},
	alerts={"Poisons et munitions","Repérez une lame sans poison ou un carquois vide avant le combat. Une fois prêt, le rappel disparaît.",
	"Vérifiez chaque arme","Sur Forever et les versions classiques à poisons d’arme, les voleurs voient quelle main manque de poison. Les autres enduits ne comptent pas.",
	"Types de poison","Sur Retail et Mists, les poisons mortels et non mortels appris sont suivis. Retail tient aussi compte de Dragon-Tempered Blades.",
	"Équipez les munitions","Les chasseurs sont avertis si les munitions sont absentes, épuisées ou incompatibles. Équipez des flèches pour arc ou arbalète et des balles pour fusil. Le sac ne suffit pas.",
	"Déplacez le rappel","Avec /nopoizen edit, déplacez et redimensionnez l’indicateur par personnage. Les données illisibles ne déclenchent aucune alerte.",
	"Réglez les sons","Choisissez un préréglage avec /nopoizen presets ou ajustez séparément le son d’alerte et celui du retour à la normale. Un mode visuel seul est disponible."},
}
end
locales.itIT = function()
return {
	here="Aperto da qui", browse="Scopri gli addon di Chev con video e link a CurseForge.",
	quests={"Missioni in gruppo","Controlla chi deve ancora prendere la missione prima di affrontare il boss.",
	"Confronta i registri","Apri il registro del gruppo con /questtogether pql. Filtra le missioni che ti mancano e condividi quelle che lo consentono.",
	"Segui gli obiettivi","Passa il mouse su una missione tracciata per vedere i progressi di ognuno. Fissala per tenerla sullo schermo. Funziona anche con FlareUI.",
	"Trova compagni","Segnala che cerchi un gruppo o invita altri giocatori dalla mappa. Scegli tu chi può vedere la tua posizione.",
	"Condividi i progressi","Visualizza obiettivi, bottino e consegne nei fumetti o in un registro separato. Scegli gli annunci e i giocatori da seguire.",
	"Partite insieme","Per un confronto completo anche i tuoi amici devono installare QuestTogether. Con /questtogether configuri condivisione, mappa e finestre."},
	actions={"Barre delle azioni","Trova subito gli incantesimi su barre che rispecchiano la disposizione dei tuoi tasti.",
	"Assegna i tasti","Apri /chocolatebars fuori dal combattimento. Trascina una cura su F e un’interruzione su Maiusc+F. I tasti di movimento restano liberi sul livello base.",
	"Organizza le barre","Usa tutta la tastiera o solo metà. Aggiungi mouse o Tartarus e posizionali separatamente. Aggancia le barre per allineare le file.",
	"Cambia forma","Controlla disponibilità e recuperi sui tasti. Per ogni forma o postura puoi modificare solo le assegnazioni necessarie.",
	"Scegli il grado","Per le magie con più gradi, fai clic destro per lanciare una volta o fissare un grado. Regola con la rotellina e torna al massimo per gli aggiornamenti automatici.",
	"Scegli un gusto","Personalizza incarti, etichette ed effetti. Se entrambi gli addon sono attivi, QuestTogether può usare lo stesso stile."},
	alerts={"Veleni e munizioni","Individua una lama senza veleno o una faretra vuota prima dello scontro. L’avviso sparisce appena sei pronto.",
	"Controlla le armi","Su Forever e sui client classici con veleni sulle armi, i Ladri vedono quale mano richiede il veleno. Gli altri rivestimenti non contano.",
	"Categorie di veleno","Su Retail e Mists vengono controllati i veleni letali e non letali appresi. Retail considera anche Dragon-Tempered Blades.",
	"Equipaggia le munizioni","I Cacciatori ricevono un avviso per munizioni esaurite, mancanti o incompatibili. Equipaggia frecce per archi e balestre o proiettili per fucili. La sola borsa non basta.",
	"Sposta l’avviso","Con /nopoizen edit sposti e ridimensioni l’indicatore per personaggio. I dati illeggibili non generano falsi allarmi.",
	"Regola i suoni","Scegli una configurazione con /nopoizen presets oppure regola separatamente avviso e conferma. Puoi anche usare solo il segnale visivo."},
}
end
locales.ptBR = function()
return {
	here="Aberto por aqui", browse="Conheça os addons do Chev, assista aos vídeos e acesse os links do CurseForge.",
	quests={"Missões em grupo","Antes de puxar o chefe, descubra quem ainda precisa pegar a missão.",
	"Compare os registros","Abra o registro do grupo com /questtogether pql. Filtre as missões que faltam e compartilhe as que permitirem.",
	"Acompanhe os objetivos","Passe o mouse sobre uma missão rastreada para ver o progresso de cada jogador. Fixe a missão na tela. Também funciona com FlareUI.",
	"Encontre parceiros","Indique que procura grupo ou convide outros jogadores pelo mapa. Você controla quem vê sua localização.",
	"Compartilhe o progresso","Veja objetivos, saques e entregas em balões ou no registro separado. Escolha o que anunciar e de quem receber atualizações.",
	"Comece com a turma","Para comparar tudo, seus amigos também precisam do QuestTogether. Ajuste compartilhamento, mapa e janelas com /questtogether."},
	actions={"Barras de ação","Encontre cada feitiço nas barras que seguem o formato dos seus dispositivos.",
	"Configure as teclas","Abra /chocolatebars fora de combate. Arraste uma cura para F e uma interrupção para Shift+F. As teclas de movimento continuam livres na camada básica.",
	"Monte o layout","Use o teclado inteiro ou uma metade. Adicione um mouse ou Tartarus, posicione cada dispositivo e encaixe as barras para alinhar as fileiras.",
	"Mude de forma","Veja recargas e disponibilidade nas teclas. Ao mudar de forma ou postura, altere só as atribuições necessárias.",
	"Escolha o grau","Em feitiços com vários graus, clique com o botão direito para lançar uma vez ou fixar o grau. Ajuste com a roda do mouse e volte ao máximo para reativar as melhorias automáticas.",
	"Escolha um sabor","Personalize as embalagens, legendas e efeitos. Com os dois addons carregados, o QuestTogether pode usar o mesmo estilo."},
	alerts={"Venenos e munição","Perceba a falta de veneno ou de munição antes da luta. O lembrete some quando tudo está pronto.",
	"Confira as armas","No Forever e nos clientes clássicos com venenos de arma, Ladinos veem em qual mão falta veneno. Outros revestimentos não contam.",
	"Tipos de veneno","No Retail e Mists, acompanhe os venenos letais e não letais aprendidos. O Retail também considera Dragon-Tempered Blades.",
	"Equipe a munição","Caçadores recebem avisos se a munição acabar, faltar ou for incompatível. Equipe flechas para arco ou besta e balas para arma de fogo. Só guardar na bolsa não basta.",
	"Mova o lembrete","Use /nopoizen edit para mover e redimensionar o aviso por personagem. Dados indisponíveis não geram alarmes falsos.",
	"Ajuste os sons","Use /nopoizen presets ou ajuste os sons de alerta e confirmação separadamente. Também é possível usar apenas o aviso visual."},
}
end
locales.ruRU = function()
return {
	here="Открыто отсюда", browse="Посмотрите ролики об аддонах Chev и скопируйте ссылки на CurseForge.",
	quests={"Задания группы","Узнайте, кто ещё не взял задание, до начала боя с боссом.",
	"Сравнение журналов","Откройте журнал группы командой /questtogether pql. Найдите недостающие задания с помощью фильтра и поделитесь доступными заданиями.",
	"Прогресс каждого","Наведите курсор на отслеживаемое задание, чтобы увидеть цели каждого игрока. Закрепите задание на экране. Поддерживается и FlareUI.",
	"Поиск спутников","Отметьте, что ищете группу, или пригласите игроков с карты. Вы решаете, кому видно ваше местоположение.",
	"Уведомления","Следите за целями, добычей и сдачей заданий в репликах или отдельном журнале. Выберите события и игроков, от которых хотите получать новости.",
	"Начало работы","Для полного сравнения друзьям тоже нужен QuestTogether. Введите /questtogether для настройки обмена данными, карты и окон."},
	actions={"Панели команд","Находите заклинания на экране по расположению клавиш под пальцами.",
	"Первые клавиши","Введите /chocolatebars вне боя. Перетащите исцеление на F, а прерывание на Shift+F. Клавиши движения сохранят своё назначение на основном слое.",
	"Раскладка","Выберите всю клавиатуру или половину. Добавьте мышь или Tartarus, расположите устройства отдельно и состыкуйте панели.",
	"Смена облика","На клавишах видны доступность и время восстановления. Для каждого облика и стойки меняйте только нужные назначения.",
	"Уровень заклинания","Если есть несколько уровней, щёлкните правой кнопкой для разового применения или закрепления уровня. Меняйте его колёсиком. Максимальный уровень вернёт автообновление.",
	"Выбор вкуса","Настройте обёртку, надписи и эффекты. Если загружены оба аддона, QuestTogether может использовать тот же стиль."},
	alerts={"Яды и боеприпасы","Заметите отсутствие яда или пустой колчан ещё до боя. Когда всё готово, напоминание исчезает.",
	"Обе руки","В Forever и классических версиях с ядами для оружия разбойники видят, на какое оружие нужно нанести яд. Другие покрытия не учитываются.",
	"Категории ядов","В Retail и Mists проверяются изученные смертельные и несмертельные яды. В Retail учитывается и Dragon-Tempered Blades.",
	"Боеприпасы","Охотники получают предупреждение, если боеприпасы закончились или не подходят. Для луков и арбалетов нужны стрелы, для ружей — пули. Наденьте их, запасов в сумке недостаточно.",
	"Положение","Команда /nopoizen edit меняет положение и масштаб для каждого персонажа. Недоступные данные не вызывают ложных предупреждений.",
	"Звуки","Выберите набор с помощью /nopoizen presets или настройте звуки предупреждения и восстановления отдельно. Есть и беззвучный режим."},
}
end
locales.koKR = function()
return {
	here="현재 애드온", browse="Chev의 애드온 소개 영상과 CurseForge 링크를 확인하세요.",
	quests={"파티 퀘스트","우두머리와 싸우기 전에 아직 퀘스트를 받지 않은 파티원을 확인하세요.",
	"퀘스트 목록 비교","/questtogether pql 명령으로 파티 퀘스트 목록을 여세요. 내가 받지 않은 퀘스트를 찾고 공유 가능한 퀘스트를 나눌 수 있습니다.",
	"파티원별 진행 상황","추적 중인 퀘스트에 마우스를 올려 각자의 목표를 확인하세요. 원하는 퀘스트를 화면에 고정할 수 있고 FlareUI도 지원합니다.",
	"동료 찾기","파티를 찾는다고 표시하거나 지도에서 다른 플레이어를 초대하세요. 내 위치를 볼 사람은 직접 정할 수 있습니다.",
	"진행 알림","목표 달성, 전리품, 퀘스트 제출 소식을 말풍선이나 별도 대화 기록으로 확인하세요. 보낼 알림과 소식을 받을 대상을 선택하세요.",
	"함께 시작하기","모든 정보를 비교하려면 친구에게도 QuestTogether가 필요합니다. /questtogether 명령으로 공유, 지도, 창을 설정하세요."},
	actions={"행동 단축바","실제 키보드와 마우스 모양을 따라 배치된 단축바에서 주문 위치를 바로 찾으세요.",
	"첫 키 설정","전투 중이 아닐 때 /chocolatebars 명령을 입력하세요. F에 치유 주문을, Shift+F에 차단기를 놓으세요. 기본 이동 키는 그대로 유지됩니다.",
	"장치 배치","키보드 전체나 한쪽 절반을 사용하세요. 마우스 또는 Tartarus를 추가하고 장치별로 위치를 조절하거나 단축바를 붙일 수 있습니다.",
	"변신과 태세","키마다 재사용 대기시간과 사용 가능 여부가 보입니다. 변신과 태세에 따라 달라지는 키만 바꾸세요.",
	"주문 등급","등급이 있는 주문을 우클릭해 한 번만 시전하거나 등급을 고정하세요. 휠로 조절하고 최고 등급으로 돌아가면 자동 승급이 켜집니다.",
	"취향에 맞는 맛","포장과 글자, 효과를 바꿔 보세요. 두 애드온을 모두 불러오면 QuestTogether에도 같은 테마를 쓸 수 있습니다."},
	alerts={"독과 탄약","전투 전에 독이 없는 무기와 빈 화살통을 확인하세요. 준비가 끝나면 알림이 사라집니다.",
	"양손 확인","Forever와 무기에 독을 바르는 클래식 버전에서는 도적의 어느 손에 독이 없는지 표시합니다. 다른 무기 강화 효과는 제외됩니다.",
	"독 종류","Retail과 Mists에서는 배운 치명 및 비치명 독을 확인합니다. Retail에서는 Dragon-Tempered Blades도 반영합니다.",
	"탄약 장착","사냥꾼의 탄약이 없거나 맞지 않으면 알려 줍니다. 활과 석궁에는 화살을, 총에는 탄환을 장착하세요. 가방에만 있으면 부족합니다.",
	"알림 위치","/nopoizen edit 명령으로 캐릭터별로 위치와 크기를 조절하세요. 게임 정보를 읽을 수 없을 때는 경고하지 않습니다.",
	"소리 설정","/nopoizen presets 명령으로 설정을 선택하거나 경고음과 복구음을 따로 조절하세요. 화면 알림만 사용할 수도 있습니다."},
}
end
locales.zhCN = function()
return {
	here="当前插件", browse="浏览 Chev 的插件，观看演示并获取 CurseForge 链接。",
	quests={"组队任务","开怪前先确认一下，还有谁没接到首领任务？",
	"对照任务日志","输入 /questtogether pql 打开队伍任务日志。并排查看队友的任务，筛选自己没接的任务，也可以分享符合条件的任务。",
	"查看队友进度","将鼠标移到追踪的任务上，查看每位队友的目标。选定一个任务即可常驻显示。也支持 FlareUI。",
	"寻找伙伴","标记自己正在找队伍，或从地图上邀请其他玩家。你可以决定谁能看到你的位置。",
	"自动通报","通过气泡或独立聊天记录查看任务目标、拾取和交任务的消息。自行选择通报的事件和想关注的队友。",
	"一起上路","要完整对照任务，请队友也安装 QuestTogether。输入 /questtogether 设置共享范围、地图和窗口样式。"},
	actions={"动作条","让屏幕上的技能和手边的按键一一对应，看到技能就知道该按哪里。",
	"设置按键","脱离战斗后输入 /chocolatebars。把治疗技能拖到 F，再按住 Shift 把打断技能拖到同一键。基础层保留移动键。",
	"安排布局","可选完整键盘或半边键盘。添加鼠标或 Tartarus，分别调整位置，也可吸附对齐动作条。",
	"切换形态","按键上会显示冷却和可用状态。切换形态或姿态时，只需重新指定有变化的按键。",
	"选择法术等级","右键点击有等级的法术，可施放一次或固定等级。也可用滚轮调节。回到最高等级即可恢复自动升级。",
	"挑选口味","自定义包装、标签和反馈效果。两个插件同时加载时，QuestTogether 也能使用相同的主题。"},
	alerts={"毒药与弹药","开战前就能发现武器没涂毒或箭袋已空。准备就绪后提示会自动消失。",
	"检查双手","在 Forever 和使用武器毒药的经典版本中，潜行者可以看到哪只手缺少毒药。其他武器涂层不算毒药。",
	"毒药类别","在正式服和熊猫人之谜中，监控已学的致命和非致命毒药。正式服也会考虑 Dragon-Tempered Blades 天赋。",
	"装备弹药","猎人缺少弹药、弹药用尽或类型不符时会收到提醒。弓和弩要装备箭，枪要装备子弹。只放在背包里不算。",
	"调整提示","输入 /nopoizen edit 预览和调整提示位置及大小。各角色独立保存。无法读取数据时不会误报。",
	"选择声音","输入 /nopoizen presets 选择预设，也可单独调整警告音和恢复音，或只保留画面提示。"},
}
end
locales.zhTW = function()
return {
	here="目前的插件", browse="瀏覽 Chev 的插件、觀看示範影片並取得 CurseForge 連結。",
	quests={"組隊任務","開打之前，先確認還有誰沒接到首領任務。",
	"比對任務日誌","輸入 /questtogether pql 開啟隊伍任務日誌。並排查看隊友的任務，篩選自己還沒接的任務，也能分享符合條件的任務。",
	"查看隊友進度","將滑鼠移到追蹤中的任務上，查看每個人的目標。選定一個任務就能固定顯示。也支援 FlareUI。",
	"尋找夥伴","標示自己正在找隊伍，或從地圖邀請其他玩家。你可以決定誰能看見你的位置。",
	"自動通報","透過對話泡泡或獨立聊天紀錄查看任務目標、拾取與交付任務的消息。自行選擇通報項目和想關注的玩家。",
	"一起出發","要完整比對任務，請隊友也安裝 QuestTogether。輸入 /questtogether 設定分享範圍、地圖與視窗外觀。"},
	actions={"快捷列","讓螢幕上的技能對應手邊的按鍵，看見技能就知道該按哪裡。",
	"設定按鍵","離開戰鬥後輸入 /chocolatebars。把治療法術拖到 F，再按住 Shift 把打斷技能拖到同一鍵。基礎層保留移動鍵。",
	"安排版面","選擇完整鍵盤或半邊鍵盤。加入滑鼠或 Tartarus，分別調整位置，也能讓快捷列互相吸附對齊。",
	"變換形態","按鍵上會顯示冷卻時間和可用狀態。變換形態或姿態時，只要重新設定有變化的按鍵。",
	"選擇法術等級","右鍵點選有等級的法術，可施放一次或固定等級。也能用滾輪調整。回到最高等級即可恢復自動升級。",
	"挑選口味","自訂包裝、標籤與回饋效果。同時載入兩個插件時，QuestTogether 也能使用相同主題。"},
	alerts={"毒藥與彈藥","開戰前就能發現武器沒上毒或箭袋已空。準備就緒後提醒會自動消失。",
	"檢查雙手","在 Forever 和使用武器毒藥的經典版本中，盜賊能看見哪隻手缺少毒藥。其他武器塗層不算毒藥。",
	"毒藥類別","在正式服和潘達利亞之謎中，追蹤已學的致命和非致命毒藥。正式服也會考量 Dragon-Tempered Blades 天賦。",
	"裝備彈藥","獵人缺少彈藥、彈藥用盡或類型不符時會收到提醒。弓和弩要裝備箭，槍要裝備子彈。只放在背包裡不算。",
	"調整提醒","輸入 /nopoizen edit 預覽並調整提醒位置與大小。各角色分開儲存。讀不到資料時不會誤報。",
	"選擇音效","輸入 /nopoizen presets 選擇預設組合，或分別調整警告與恢復音效，也可只顯示畫面提醒。"},
}
end
locales.esMX = locales.esES
function Lib.Portfolio(locale)
	local text = (locales[locale] or locales.enUS)()
	local entries = {}
	for i, spec in ipairs(catalog) do
		local article, rows = text[spec.tag], {}
		for n, icon in ipairs(spec.icons) do
			rows[n] = { icon=icon, title=article[2*n+1], text=article[2*n+2] }
		end
		local project = Lib.AddonListing(spec.id)
		entries[i] = { id=spec.id, title=project.title, command=project.command, url=Lib.AddonURL(spec.id),
			color=spec.color, poster=spec.poster, duration=spec.duration, ratio=spec.ratio,
			tag=article[1], lead=article[2], rows=rows }
	end
	return entries, text.here, text.browse
end
function Lib.PortfolioHint(locale)
	return (locales[locale] or locales.enUS)().browse
end
