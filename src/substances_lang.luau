-- Substances Overhaul: player-facing text.
--
-- Every language is one table with the same keys. Lines are written the way
-- people actually talk (slang is welcome). To add a language: copy the "en"
-- block, translate it, and add its game language id to M.byGameLanguage.
-- Missing keys fall back to English.

local M = {}

M.texts = {
    en = {
        focusLost = { "Can't... focus... need a smoke.", "Losing it... hands won't stop shaking." },
        buzz = { "Ahh... that hits the spot.", "Damn, I needed that." },
        buzzWeak = { "Can barely feel it anymore...", "These used to hit way harder." },
        craving = { "I could really use a smoke...", "Man, I'm dying for a cig." },
        withdrawal = { "Hands are shaking. Need a smoke, NOW.", "Can't think straight without a cig." },
        overdose = { "Ugh... head's spinning. Too many.", "Whoa... I'm gonna be sick." },
        relief = { "Finally...", "Oh yeah, there it is." },
        cough = "*cough cough*",
        reset = "Substances Overhaul: progress reset.",
        hud_normal = "Nicotine: fine",
        hud_buzz = "Nicotine: buzzed",
        hud_craving = "Nicotine: craving",
        hud_withdrawal = "Nicotine: WITHDRAWAL",
        hud_overdose = "Nicotine: dizzy",
        checkup_prompt = "Lung check-up  $%d",
        checkup_hold = "Hold %s",
        checkup_noMoney = "Not enough cash for the check-up.",
        doctor_light = { "Doc says my lungs are a bit dirty. Nothing a few days off the smokes won't fix.", "\"Cut down a little,\" he says. Sure, doc." },
        doctor_medium = { "Doc showed me the X-ray. Didn't like what I saw.", "\"You keep this up, you'll need a new pair,\" the doc says." },
        doctor_heavy = { "Doc says my lungs look like an 80-year-old's. Some of that ain't coming back.", "He didn't even joke this time. Lungs are wrecked." },
        cleanDay = "A whole day without a smoke. Who'd have thought.",
    },
    es = {
        focusLost = { "No me puedo concentrar... necesito un pucho.", "Se me va... no paro de temblar." },
        buzz = { "Ahh... qué bien que pega.", "Uff, lo necesitaba." },
        buzzWeak = { "Ya ni lo siento...", "Antes me pegaba mucho más." },
        craving = { "Necesito un pucho...", "Me muero por un faso." },
        withdrawal = { "Me tiemblan las manos. Necesito un pucho YA.", "No puedo pensar sin fumar." },
        overdose = { "Uf... me re mareé. Me pasé.", "Todo me da vueltas..." },
        relief = { "Por fin...", "Ahora sí, papá." },
        cough = "*cof cof*",
        reset = "Substances Overhaul: progreso borrado.",
        hud_normal = "Nicotina: bien",
        hud_buzz = "Nicotina: subidón",
        hud_craving = "Nicotina: ansiedad",
        hud_withdrawal = "Nicotina: ABSTINENCIA",
        hud_overdose = "Nicotina: mareado",
        checkup_prompt = "Chequeo de pulmones  $%d",
        checkup_hold = "Mantené %s",
        checkup_noMoney = "No me alcanza la plata para el chequeo.",
        doctor_light = { "El doctor dice que tengo los pulmones medio sucios. Nada que unos días sin fumar no arreglen.", "\"Bajale un poco\", me dice. Sí, doc, seguro." },
        doctor_medium = { "El doctor me mostró la placa. No me gustó nada lo que vi.", "\"Si seguís así vas a necesitar pulmones nuevos\", me tiró el doctor." },
        doctor_heavy = { "Dice el doctor que tengo pulmones de abuelo de 80. Algo de eso ya no vuelve.", "Ni siquiera hizo un chiste esta vez. Tengo los pulmones hechos pelota." },
        cleanDay = "Un día entero sin un pucho. Quién lo diría.",
    },
    pt = {
        focusLost = { "Não consigo... focar... preciso fumar.", "Tô perdendo o foco... não para de tremer." },
        buzz = { "Ahh... isso que é vida.", "Caramba, eu tava precisando." },
        buzzWeak = { "Nem sinto mais nada...", "Antes batia bem mais forte." },
        craving = { "Tô precisando de um cigarrinho...", "Tô morrendo por um cigarro." },
        withdrawal = { "Minhas mãos tão tremendo. Preciso fumar JÁ.", "Não consigo pensar sem um cigarro." },
        overdose = { "Eita... tô zonzo. Exagerei.", "Tá tudo girando..." },
        relief = { "Finalmente...", "Ahh, agora sim." },
        cough = "*cof cof*",
        reset = "Substances Overhaul: progresso apagado.",
        hud_normal = "Nicotina: de boa",
        hud_buzz = "Nicotina: na brisa",
        hud_craving = "Nicotina: fissura",
        hud_withdrawal = "Nicotina: ABSTINÊNCIA",
        hud_overdose = "Nicotina: zonzo",
    },
    fr = {
        focusLost = { "J'arrive pas... à me concentrer... il me faut une clope.", "Ça m'échappe... je tremble trop." },
        buzz = { "Ahh... ça fait du bien.", "Putain, j'en avais besoin." },
        buzzWeak = { "Je sens presque plus rien...", "Avant ça tapait beaucoup plus." },
        craving = { "Je me grillerais bien une clope...", "Je crève d'envie d'une clope." },
        withdrawal = { "J'ai les mains qui tremblent. Il me faut une clope, LÀ.", "J'arrive pas à me concentrer sans clope." },
        overdose = { "Ouh... la tête me tourne. J'ai abusé.", "Tout tourne..." },
        relief = { "Enfin...", "Ahh, voilà." },
        cough = "*kof kof*",
        reset = "Substances Overhaul : progression effacée.",
        hud_normal = "Nicotine : ça va",
        hud_buzz = "Nicotine : planant",
        hud_craving = "Nicotine : en manque",
        hud_withdrawal = "Nicotine : SEVRAGE",
        hud_overdose = "Nicotine : étourdi",
    },
    de = {
        focusLost = { "Kann mich... nicht konzentrieren... brauch 'ne Kippe.", "Ich verlier's... das Zittern hört nicht auf." },
        buzz = { "Ahh... das tut gut.", "Mann, das hab ich gebraucht." },
        buzzWeak = { "Ich merk kaum noch was...", "Früher hat das viel mehr reingeknallt." },
        craving = { "Ich bräuchte echt 'ne Kippe...", "Ich sterbe für 'ne Kippe." },
        withdrawal = { "Meine Hände zittern. Ich brauch JETZT 'ne Kippe.", "Ohne Kippe kann ich nicht klar denken." },
        overdose = { "Uff... mir ist schwindlig. Zu viele.", "Alles dreht sich..." },
        relief = { "Endlich...", "Ahh, so ist's gut." },
        cough = "*hust hust*",
        reset = "Substances Overhaul: Fortschritt zurückgesetzt.",
        hud_normal = "Nikotin: okay",
        hud_buzz = "Nikotin: high",
        hud_craving = "Nikotin: Schmacht",
        hud_withdrawal = "Nikotin: ENTZUG",
        hud_overdose = "Nikotin: schwindlig",
    },
    it = {
        focusLost = { "Non riesco... a concentrarmi... mi serve una paglia.", "Lo perdo... non smetto di tremare." },
        buzz = { "Ahh... ci voleva proprio.", "Cavolo, ne avevo bisogno." },
        buzzWeak = { "Non la sento quasi più...", "Prima mi prendeva molto di più." },
        craving = { "Mi farei proprio una paglia...", "Muoio dalla voglia di una sigaretta." },
        withdrawal = { "Mi tremano le mani. Mi serve una paglia, ORA.", "Non riesco a pensare senza fumare." },
        overdose = { "Uff... mi gira la testa. Ho esagerato.", "Gira tutto..." },
        relief = { "Finalmente...", "Ahh, ecco." },
        cough = "*coff coff*",
        reset = "Substances Overhaul: progressi azzerati.",
        hud_normal = "Nicotina: ok",
        hud_buzz = "Nicotina: su di giri",
        hud_craving = "Nicotina: voglia",
        hud_withdrawal = "Nicotina: ASTINENZA",
        hud_overdose = "Nicotina: stordito",
    },
    pl = {
        focusLost = { "Nie mogę... się skupić... muszę zapalić.", "Tracę to... ręce mi latają." },
        buzz = { "Ahh... od razu lepiej.", "Kurde, tego mi było trzeba." },
        buzzWeak = { "Już prawie nic nie czuję...", "Kiedyś to bardziej wchodziło." },
        craving = { "Zapaliłbym szluga...", "Umieram bez fajki." },
        withdrawal = { "Ręce mi się trzęsą. Muszę zapalić, TERAZ.", "Nie mogę myśleć bez fajki." },
        overdose = { "Ugh... kręci mi się w głowie. Przesadziłem.", "Wszystko wiruje..." },
        relief = { "Nareszcie...", "Ahh, no i jest." },
        cough = "*khe khe*",
        reset = "Substances Overhaul: postęp wyzerowany.",
        hud_normal = "Nikotyna: ok",
        hud_buzz = "Nikotyna: faza",
        hud_craving = "Nikotyna: głód",
        hud_withdrawal = "Nikotyna: ODSTAWIENIE",
        hud_overdose = "Nikotyna: zawroty",
    },
    ru = {
        focusLost = { "Не могу... сосредоточиться... надо закурить.", "Срывает... руки не перестают трястись." },
        buzz = { "Ааах... вот это кайф.", "Блин, как же мне это было нужно." },
        buzzWeak = { "Уже почти не вставляет...", "Раньше вставляло куда сильнее." },
        craving = { "Щас бы сигаретку...", "Умираю, как курить хочу." },
        withdrawal = { "Руки трясутся. Мне надо закурить, СРОЧНО.", "Не могу соображать без сигареты." },
        overdose = { "Ух... голова кружится. Перебор.", "Всё плывёт..." },
        relief = { "Наконец-то...", "Ааа, вот оно." },
        cough = "*кхе-кхе*",
        reset = "Substances Overhaul: прогресс сброшен.",
        hud_normal = "Никотин: норм",
        hud_buzz = "Никотин: кайф",
        hud_craving = "Никотин: тянет",
        hud_withdrawal = "Никотин: ЛОМКА",
        hud_overdose = "Никотин: кружится",
    },
}

-- Cocaine lines, merged into the tables above (kept apart so each substance's
-- text is easy to find). Lines avoid gendered words: Jason and Lucia both say them.
local COCAINE = {
    en = {
        coke_buzz = { "Ohhh yeah. I can do anything.", "Whoa... now we're talking." },
        coke_buzzWeak = { "That barely did anything...", "Gonna need more than one bump." },
        coke_relief = { "That's better. Way better.", "There it is... back in business." },
        coke_crash = { "Ugh, coming down. Everything feels heavy.", "And there goes the high. Feel like garbage." },
        coke_craving = { "Could really go for a bump right now...", "Where'd I put that bag..." },
        coke_withdrawal = { "Can't even get up... need a line.", "Running on empty. I need some blow." },
        coke_overdose = { "Heart's going crazy... too much.", "Whoa, whoa... chest is pounding." },
        coke_hooked = { "Damn... I already want another one.", "One more wouldn't hurt... right?" },
        coke_forgot = "Substances Overhaul: learned cocaine items forgotten.",
    },
    es = {
        coke_buzz = { "Uhh, sí... me siento invencible.", "Uf... esta merca está buenísima." },
        coke_buzzWeak = { "Ni me movió...", "Con un tiro ya no me alcanza." },
        coke_relief = { "Ahora sí. Mucho mejor.", "Ahí está... volví." },
        coke_crash = { "Uf, el bajón. Me pesa todo.", "Se fue el viaje. Me siento una mierda." },
        coke_craving = { "Me vendría bárbaro un tiro ahora...", "¿Dónde dejé la bolsita...?" },
        coke_withdrawal = { "No me puedo ni levantar... necesito un tiro.", "No doy más. Necesito falopa." },
        coke_overdose = { "El corazón me va a mil... me pasé.", "Pará, pará... me late todo el pecho." },
        coke_hooked = { "La puta... ya quiero otro.", "Uno más no hace nada... ¿no?" },
        coke_forgot = "Substances Overhaul: ítems de cocaína aprendidos borrados.",
    },
    pt = {
        coke_buzz = { "Aaah, isso... me sinto invencível.", "Nossa... esse pó é dos bons." },
        coke_buzzWeak = { "Nem senti nada...", "Uma carreira só não dá mais." },
        coke_relief = { "Agora sim. Bem melhor.", "Aí está... voltei." },
        coke_crash = { "Putz, a bad bateu. Tá tudo pesado.", "Acabou a brisa. Tô um lixo." },
        coke_craving = { "Uma carreira agora cairia bem...", "Cadê aquele saquinho..." },
        coke_withdrawal = { "Não consigo nem levantar... preciso de pó.", "Tô no bagaço. Preciso de uma carreira." },
        coke_overdose = { "O coração tá disparado... exagerei.", "Calma, calma... o peito tá batendo forte." },
        coke_hooked = { "Caramba... já quero outra.", "Só mais uma não faz mal... né?" },
    },
    fr = {
        coke_buzz = { "Ohh ouais... je suis invincible.", "Putain... elle est bonne, celle-là." },
        coke_buzzWeak = { "J'ai presque rien senti...", "Une trace, ça suffit plus." },
        coke_relief = { "Ah, ça va mieux. Beaucoup mieux.", "Voilà... je suis de retour." },
        coke_crash = { "La descente... tout est lourd.", "C'est fini, le trip. Je me sens comme une merde." },
        coke_craving = { "Une petite trace, là, ça serait parfait...", "Où j'ai mis le pochon..." },
        coke_withdrawal = { "J'arrive même pas à bouger... il me faut une trace.", "Je suis à plat. Il me faut de la coke." },
        coke_overdose = { "Mon cœur s'emballe... j'ai abusé.", "Oh là, oh là... ça cogne dans ma poitrine." },
        coke_hooked = { "Merde... j'en veux déjà une autre.", "Une de plus, ça fera pas de mal... hein ?" },
    },
    de = {
        coke_buzz = { "Ohh ja... ich bin unbesiegbar.", "Alter... das Zeug ist richtig gut." },
        coke_buzzWeak = { "Hab kaum was gemerkt...", "Eine Line reicht nicht mehr." },
        coke_relief = { "Jetzt geht's. Viel besser.", "Da ist es... wieder am Start." },
        coke_crash = { "Ugh, das Runterkommen. Alles ist schwer.", "Der Kick ist weg. Fühl mich wie Müll." },
        coke_craving = { "Jetzt 'ne Line, das wär's...", "Wo hab ich das Tütchen hingetan..." },
        coke_withdrawal = { "Komm nicht mal hoch... brauch 'ne Line.", "Total am Ende. Ich brauch Koks." },
        coke_overdose = { "Mein Herz rast... zu viel.", "Whoa, whoa... die Brust hämmert." },
        coke_hooked = { "Verdammt... ich will schon die nächste.", "Eine mehr schadet doch nicht... oder?" },
    },
    it = {
        coke_buzz = { "Ohh sì... mi sento invincibile.", "Cazzo... questa bamba è buona." },
        coke_buzzWeak = { "Non l'ho quasi sentita...", "Una riga non basta più." },
        coke_relief = { "Ora sì. Molto meglio.", "Eccola... ci siamo di nuovo." },
        coke_crash = { "Uff, la botta sta finendo. È tutto pesante.", "È finita la botta. Mi sento uno schifo." },
        coke_craving = { "Una riga adesso ci starebbe proprio...", "Dove ho messo la bustina..." },
        coke_withdrawal = { "Non riesco nemmeno ad alzarmi... mi serve una riga.", "Sono a terra. Mi serve della bamba." },
        coke_overdose = { "Il cuore va a mille... ho esagerato.", "Calma, calma... mi martella il petto." },
        coke_hooked = { "Merda... ne voglio già un'altra.", "Una in più non fa male... no?" },
    },
    pl = {
        coke_buzz = { "Ooo tak... jestem nie do zatrzymania.", "Kurde... dobry ten towar." },
        coke_buzzWeak = { "Prawie nic nie czuję...", "Jedna kreska już nie wystarcza." },
        coke_relief = { "No, teraz lepiej. Dużo lepiej.", "Jest... wracam do gry." },
        coke_crash = { "Ugh, zjazd. Wszystko ciąży.", "Faza zeszła. Czuję się jak śmieć." },
        coke_craving = { "Kreska by się teraz przydała...", "Gdzie jest ta torebka..." },
        coke_withdrawal = { "Nie mogę się nawet ruszyć... potrzebuję kreski.", "Jadę na oparach. Potrzebuję koksu." },
        coke_overdose = { "Serce wali jak szalone... za dużo.", "Spokojnie, spokojnie... klatka mi łomocze." },
        coke_hooked = { "Cholera... już chcę następną.", "Jeszcze jedna nie zaszkodzi... nie?" },
    },
    ru = {
        coke_buzz = { "Ооо да... меня не остановить.", "Чёрт... отличный порошок." },
        coke_buzzWeak = { "Почти ничего не чувствую...", "Одной дорожки уже мало." },
        coke_relief = { "Вот теперь лучше. Намного лучше.", "Вот оно... снова в деле." },
        coke_crash = { "Ох, отходняк. Всё такое тяжёлое.", "Кайф прошёл. Чувствую себя как дерьмо." },
        coke_craving = { "Сейчас бы дорожку...", "Где этот пакетик..." },
        coke_withdrawal = { "Даже встать не могу... нужна дорожка.", "Сил ноль. Нужен кокс." },
        coke_overdose = { "Сердце колотится как бешеное... перебор.", "Тише, тише... в груди всё стучит." },
        coke_hooked = { "Чёрт... уже хочу ещё.", "Ещё одна не повредит... да?" },
    },
}
for lang, lines in pairs(COCAINE) do
    local t = M.texts[lang]
    if t then
        for k, v in pairs(lines) do t[k] = v end
    end
end

-- Joint lines. Same keys as the cigarette ones with "joint_" in front, plus
-- the ones only the joint has. Kept apart so each substance reads on its own.
local jointTexts = {
    en = {
        buzz = { "Ohh yeah... that's the good stuff.", "Okay. Okay. Everything's chill now." },
        buzzWeak = { "Barely feel this anymore...", "Need way more than this to get there now." },
        overdose = { "Oh no... I'm greening out. Sit down, sit down.", "Way too much... everything's spinning." },
        greenOver = { "Okay... I think I'm coming back.", "Phew. Never smoking that much again. Probably." },
        relief = { "Ahh... that takes the edge off.", "Finally, I can relax." },
        craving = { "Could really go for a joint right now...", "Man, I wanna smoke one." },
        withdrawal = { "Everything's pissing me off. Need to roll one.", "Can't relax at all without a smoke." },
        marked = "Got it: that was a joint.",
        unmarked = "Got it: that was a cigarette.",
        nothingToFix = "Nothing smoked recently to fix.",
    },
    es = {
        buzz = { "Uhh... qué buen faso.", "Bueno. Bueno. Ahora está todo tranqui." },
        buzzWeak = { "Ya casi ni me pega...", "Ahora necesito mucho más para volar." },
        overdose = { "Uh no... me bajó la presión. Me pegó la pálida.", "Me re pasé... todo me da vueltas." },
        greenOver = { "Bueno... creo que ya vuelvo.", "Uff. Nunca más fumo tanto. Bah, capaz." },
        relief = { "Ahh... ahora sí, más tranqui.", "Por fin me relajo." },
        craving = { "Me fumaría un porro ahora...", "Uh, qué ganas de un faso." },
        withdrawal = { "Todo me pone de mal humor. Necesito armar uno.", "No me puedo relajar sin fumar." },
        marked = "Listo: eso fue un porro.",
        unmarked = "Listo: eso fue un pucho.",
        nothingToFix = "No fumaste nada hace poco.",
    },
    pt = {
        buzz = { "Ahh... que brisa boa.", "Beleza. Agora tá tudo de boa." },
        buzzWeak = { "Quase não bate mais...", "Agora preciso de muito mais pra chapar." },
        overdose = { "Ih... deu bad. Minha pressão caiu.", "Exagerei... tá tudo girando." },
        greenOver = { "Beleza... acho que tô voltando.", "Ufa. Nunca mais fumo tanto. Talvez." },
        relief = { "Ahh... agora sim, relaxei.", "Finalmente, de boa." },
        craving = { "Bem que eu fumaria um baseado agora...", "Mano, que vontade de um beck." },
        withdrawal = { "Tudo tá me irritando. Preciso bolar um.", "Não consigo relaxar sem fumar." },
        marked = "Beleza: isso foi um baseado.",
        unmarked = "Beleza: isso foi um cigarro.",
        nothingToFix = "Você não fumou nada agora há pouco.",
    },
    fr = {
        buzz = { "Ahh... elle est bonne celle-là.", "Bon. Bon. Tout est tranquille maintenant." },
        buzzWeak = { "Je la sens presque plus...", "Il m'en faut beaucoup plus maintenant." },
        overdose = { "Oh non... je fais un bad. Je vais m'asseoir.", "J'ai trop abusé... tout tourne." },
        greenOver = { "Bon... je crois que ça revient.", "Pfiou. Plus jamais autant. Enfin, on verra." },
        relief = { "Ahh... ça détend.", "Enfin, je me pose." },
        craving = { "Je fumerais bien un joint là...", "J'ai trop envie d'un pét'." },
        withdrawal = { "Tout m'énerve. Faut que j'en roule un.", "J'arrive pas à me détendre sans fumer." },
        marked = "Compris : c'était un joint.",
        unmarked = "Compris : c'était une clope.",
        nothingToFix = "Rien fumé récemment.",
    },
    de = {
        buzz = { "Ohh ja... das ist das gute Zeug.", "Okay. Okay. Alles entspannt jetzt." },
        buzzWeak = { "Merk kaum noch was...", "Brauch jetzt viel mehr, um high zu werden." },
        overdose = { "Oh nein... ich klapp gleich weg. Erstmal hinsetzen.", "Viel zu viel... alles dreht sich." },
        greenOver = { "Okay... ich glaub, ich komm wieder klar.", "Puh. Nie wieder so viel. Wahrscheinlich." },
        relief = { "Ahh... das nimmt die Spannung raus.", "Endlich kann ich chillen." },
        craving = { "Jetzt 'nen Joint, das wär's...", "Mann, ich will einen durchziehen." },
        withdrawal = { "Alles nervt. Ich muss einen bauen.", "Kann ohne Gras überhaupt nicht runterkommen." },
        marked = "Alles klar: das war ein Joint.",
        unmarked = "Alles klar: das war eine Kippe.",
        nothingToFix = "Nichts geraucht in letzter Zeit.",
    },
    it = {
        buzz = { "Ahh... questa è roba buona.", "Ok. Ok. Adesso è tutto tranquillo." },
        buzzWeak = { "Quasi non la sento più...", "Adesso me ne serve molta di più." },
        overdose = { "Oh no... mi sta salendo la scimmia. Mi siedo.", "Troppo... gira tutto." },
        greenOver = { "Ok... credo che sto tornando.", "Uff. Mai più così tanto. Forse." },
        relief = { "Ahh... così va meglio.", "Finalmente mi rilasso." },
        craving = { "Mi farei proprio una canna adesso...", "Che voglia di uno spinello." },
        withdrawal = { "Mi dà fastidio tutto. Devo rollarne una.", "Non riesco a rilassarmi senza fumare." },
        marked = "Ok: quella era una canna.",
        unmarked = "Ok: quella era una sigaretta.",
        nothingToFix = "Non hai fumato niente di recente.",
    },
    pl = {
        buzz = { "Ooo tak... dobre zioło.", "Dobra. Dobra. Teraz jest luzik." },
        buzzWeak = { "Prawie już nie czuję...", "Teraz potrzebuję dużo więcej, żeby odlecieć." },
        overdose = { "O nie... mam zjazd. Muszę usiąść.", "Za dużo... wszystko się kręci." },
        greenOver = { "Dobra... chyba wracam.", "Uff. Nigdy więcej tyle. Chyba." },
        relief = { "Ahh... od razu luźniej.", "Wreszcie mogę wyluzować." },
        craving = { "Zapaliłbym teraz jointa...", "Ale bym zajarał." },
        withdrawal = { "Wszystko mnie wkurza. Muszę skręcić jednego.", "Nie mogę wyluzować bez palenia." },
        marked = "Jasne: to był joint.",
        unmarked = "Jasne: to był fajek.",
        nothingToFix = "Nic ostatnio nie paliłeś.",
    },
    ru = {
        buzz = { "Ооо да... хорошая трава.", "Так. Так. Теперь всё спокойно." },
        buzzWeak = { "Почти не вставляет уже...", "Теперь нужно куда больше, чтобы накрыло." },
        overdose = { "Ой нет... меня кроет. Надо присесть.", "Перебор... всё плывёт." },
        greenOver = { "Так... кажется, отпускает.", "Фух. Больше никогда столько. Наверное." },
        relief = { "Ааа... вот так полегче.", "Наконец-то расслабился." },
        craving = { "Щас бы косячок...", "Блин, как дунуть хочется." },
        withdrawal = { "Всё бесит. Надо забить косяк.", "Не могу расслабиться без травы." },
        marked = "Понял: это был косяк.",
        unmarked = "Понял: это была сигарета.",
        nothingToFix = "Ты ничего не курил недавно.",
    },
}
for lang, t in pairs(jointTexts) do
    local target = M.texts[lang]
    if target then
        for k, v in pairs(t) do target["joint_" .. k] = v end
    end
end

-- In GTA VI, LOCALIZATION::GET_CURRENT_LANGUAGE returns a hash, not an index.
-- Known hashes go here. The mod logs the hash it sees, so players of other
-- languages can report theirs ("game language id <number>" in vise.log).
M.byGameLanguageHash = {
    [-1550563088] = "es",  -- seen on a Spanish game
}

-- Old RAGE eLanguage indexes, in case a build returns those instead.
M.byGameLanguageIndex = {
    [0] = "en", [1] = "fr", [2] = "de", [3] = "it", [4] = "es", [5] = "pt",
    [6] = "pl", [7] = "ru", [11] = "es",
}

function M.fromGameId(id)
    if type(id) ~= "number" then return nil end
    return M.byGameLanguageHash[id] or M.byGameLanguageIndex[id]
end

-- Returns a lookup function: t("buzz") -> string or list.
function M.make(lang)
    local base = M.texts.en
    local chosen = M.texts[lang] or base
    return function(key)
        local v = chosen[key]
        if v == nil then v = base[key] end
        return v
    end
end

return M
