-- Denkvragen: kansen, denkfouten, drogredenen en logica. Zelfde opbouw als ks_filosofie_data.lua:
-- secs = uitleg per scherm, qs = { id, sectie, vraag, goed, { drie foute }, waarom }. Id's nooit hernummeren.

return {
{ key = "k", name = "Kansen", sub = "Waar je gevoel voor toeval de mist in gaat",
secs = {
    { t = "Drie deuren", p = {
        "Achter een van drie deuren staat een auto, achter de andere twee een geit. Jij kiest deur 1. De spelleider weet waar de auto staat en opent een andere deur met een geit, zeg deur 3. Je mag wisselen naar deur 2. Doen?",
        "Ja. Je gevoel zegt: er zijn nog twee deuren, dus vijftig-vijftig. Maar bij je eerste keuze had je 1 op 3 kans om goed te zitten, en dat verandert niet doordat de spelleider een geit laat zien. Dat kan hij immers altijd. De overige 2 op 3 zit dus nu in die ene andere deur.",
        "Het voelt beter met honderd deuren. Jij kiest er een, de spelleider opent er 98 met een geit en laat er een dicht. Blijf je dan nog bij je eerste gok?" },
      k = "Wisselen wint in 2 van de 3 gevallen. De truc zit erin dat de spelleider weet waar de auto staat." },
    { t = "De positieve test", p = {
        "Een ziekte komt voor bij 1 op de 1000 mensen. Een test vindt iedereen die ziek is, maar geeft ook bij 5% van de gezonde mensen een positieve uitslag. Jij test positief, zonder klachten. Hoe groot is de kans dat je ziek bent?",
        "Veel mensen zeggen 95%. Reken met mensen in plaats van procenten. Van 1000 mensen is er 1 ziek, en die test positief. Van de 999 gezonde testen er ongeveer 50 ook positief. Dus van de 51 positieve uitslagen hoort er 1 bij een zieke: ongeveer 2%.",
        "De fout heet het vergeten van de basiskans: hoe vaak iets voorkomt voordat je gaat testen. Hoe zeldzamer de ziekte, hoe meer valse alarmen." },
      v = "Hetzelfde speelt bij software die fraudeurs of terroristen moet vinden. Zoek je iets zeldzaams in een grote groep, dan is bijna iedereen die je eruit haalt onschuldig.",
      k = "Vraag eerst: hoe vaak komt het voor? Reken met aantallen mensen, niet met percentages." },
    { t = "De munt heeft geen geheugen", p = {
        "Een munt valt vijf keer achter elkaar op kop. De zesde keer moet het nu wel munt worden. Dat is de gokkersdrogreden. De kans blijft 1 op 2, want de munt weet niet wat er gebeurd is.",
        "De verwarring komt door de wet van de grote aantallen. Op de lange duur komt het percentage kop inderdaad dicht bij de helft. Niet doordat het toeval iets goedmaakt, maar doordat vijf extra keer kop niets meer voorstelt op tienduizend worpen.",
        "Toeval ziet er ook minder eerlijk uit dan je denkt. Laat iemand een rijtje worpen verzinnen en er zit bijna nooit vijf keer hetzelfde achter elkaar in. In een echte rij van honderd worpen zit dat er bijna altijd wel in." },
      k = "Losse kansen onthouden niets. Reeksen horen bij toeval." },
    { t = "Terug naar het gemiddelde", p = {
        "Een vlieginstructeur merkt: na een preek gaat een slechte landing de volgende keer beter, na een compliment gaat een goede landing slechter. Dus preken werkt en complimenten niet. Of toch niet?",
        "Een heel slechte landing is voor een deel pech, een heel goede voor een deel geluk. De volgende keer zijn pech en geluk weer gewoon verdeeld, dus ligt de prestatie dichter bij het gemiddelde. Ook zonder preek of compliment.",
        "Dit heet regressie naar het gemiddelde. Je ziet het overal: een topseizoen wordt zelden herhaald, na je ergste hoofdpijn volgt verbetering, en een flitspaal op de gevaarlijkste plek van dit jaar lijkt altijd te werken." },
      k = "Na iets uitzonderlijks volgt meestal iets gewoners. Zoek pas daarna naar een oorzaak." },
    { t = "De vliegtuigen die niet terugkwamen", p = {
        "In de Tweede Wereldoorlog bekeken de Amerikanen waar teruggekeerde bommenwerpers de meeste kogelgaten hadden: in vleugels en romp, weinig in de motoren. Daar moest dus extra pantser komen.",
        "Statisticus Abraham Wald dacht andersom. Je ziet alleen de toestellen die terugkwamen. Een gat in de vleugel kun je blijkbaar overleven. Toestellen die in de motor waren geraakt, stonden niet op het vliegveld. Dus moet het pantser juist waar je geen gaten ziet.",
        "Dit heet overlevingsvertekening (survivorship bias). Je hoort het ook bij succesverhalen: 'ik stopte met school en werd miljonair'. Wie stopte en geen miljonair werd, staat niet in het tijdschrift." },
      k = "Vraag altijd: wie of wat zie ik hier niet, omdat het is afgevallen?" },
},
qs = {
    { "k.01", 1, "Waarom is wisselen bij de drie deuren slim?", "Je eerste keuze blijft 1 op 3, de rest zit in de andere deur", { "Je eerste keuze wordt 1 op 2, net als die andere deur", "De spelleider opent meestal de deur waar de auto achter staat", "De auto wordt verplaatst nadat jij je eerste keuze hebt gemaakt" }, "De spelleider kan altijd een geit tonen, dus dat vertelt je niets over je eigen deur. De 2 op 3 van de andere deuren schuift naar de ene die dicht blijft." },
    { "k.02", 1, "De spelleider weet niet waar de auto staat en opent toevallig een deur met een geit. Hoe groot is je kans als je wisselt?", "1 op 2", { "2 op 3", "1 op 3", "3 op 4" }, "Nu had hij ook de auto kunnen treffen. Dat hij een geit vond, is nieuwe informatie, ook over jouw deur. De twee dichte deuren zijn dan even kansrijk." },
    { "k.03", 2, "Een ziekte treft 1 op 10.000 mensen. De test vindt alle zieken en geeft bij 1% van de gezonden vals alarm. Je test positief. Hoe groot is de kans dat je ziek bent?", "Ongeveer 1%", { "Ongeveer 99%", "Ongeveer 50%", "Ongeveer 10%" }, "Van 10.000 mensen: 1 zieke met een positieve test, en ongeveer 100 gezonden met vals alarm. Dus 1 van de 101." },
    { "k.04", 2, "Een camera herkent gezochte criminelen en vergist zich bij 1 op de 1000 gewone mensen. Hij hangt op een station met 250.000 reizigers per dag. Wat gebeurt er?", "Elke dag ongeveer 250 onschuldigen in beeld", { "Elke dag ongeveer 2 onschuldigen in beeld", "Elke dag ongeveer 1000 criminelen in beeld", "Bijna nooit iemand die onschuldig is in beeld" }, "250.000 gedeeld door 1000 is 250. '99,9% goed' klinkt veilig, maar de groep is groot en criminelen zijn zeldzaam." },
    { "k.05", 3, "Bij roulette viel acht keer achter elkaar rood. Wat is nu slim om op te zetten?", "Het maakt niet uit", { "Zwart, want dat is aan de beurt", "Rood, want dat loopt nu goed", "Nul, want dat valt nooit op" }, "Het balletje heeft geen geheugen. En door de nul verlies je op de lange duur toch." },
    { "k.06", 3, "Een gezin heeft twee kinderen. Je weet: minstens één is een meisje. Hoe groot is de kans dat het er twee zijn?", "1 op 3", { "1 op 2", "1 op 4", "2 op 3" }, "Mogelijk waren jongen-jongen, jongen-meisje, meisje-jongen en meisje-meisje. De eerste valt af. Van de drie die overblijven is er één met twee meisjes." },
    { "k.07", 4, "De slechtste tien leerlingen van toets 1 krijgen bijles en scoren bij toets 2 gemiddeld een punt hoger. Wat kun je zeggen?", "Een deel van de winst was ook zonder bijles te verwachten", { "De bijles leverde precies een punt per leerling op", "De bijles had geen enkel effect op deze tien leerlingen", "Toets 2 moet wel makkelijker zijn geweest dan toets 1" }, "Wie het laagst scoorde, had voor een deel pech. Regressie naar het gemiddelde. Je hebt een vergelijkbare groep zonder bijles nodig om het effect te zien." },
    { "k.08", 5, "'Vroeger bouwden ze beter: kijk naar al die mooie oude huizen.' Wat gaat hier mis?", "De slechte oude huizen zijn allang gesloopt", { "De nieuwe huizen zijn nog te jong om mooi te zijn", "De oude huizen zijn later allemaal opgeknapt", "De smaak van mensen verandert door de jaren heen" }, "Overlevingsvertekening: je vergelijkt de beste van toen met alles van nu." },
    { "k.09", 5, "Waar wilde Wald extra pantser op de bommenwerpers?", "Waar de teruggekeerde toestellen weinig gaten hadden", { "Waar de teruggekeerde toestellen veel gaten hadden", "Waar de bemanning van het toestel het dichtst bij zat", "Waar extra gewicht het vliegen het minst zou hinderen" }, "Toestellen die daar geraakt waren kwamen niet terug. Wat je niet ziet, was het belangrijkst." },
    { "k.10", 3, "In een klas zitten 23 leerlingen. Hoe groot is de kans dat er twee op dezelfde dag jarig zijn?", "Iets meer dan 50%", { "Ongeveer 6%", "Ongeveer 23%", "Bijna 100%" }, "Met 23 mensen kun je 253 tweetallen maken. Elk tweetal heeft een kleine kans, samen kom je net boven de helft uit." },
} },

{ key = "f", name = "Denkfouten", sub = "Hoe je hersenen de bocht afsnijden",
secs = {
    { t = "Snel en langzaam denken", p = {
        "Een racket en een bal kosten samen 1,10 euro. Het racket kost een euro meer dan de bal. Wat kost de bal?",
        "Bijna iedereen denkt meteen: 10 cent. Maar dan kost het racket 1,10 en samen 1,20. De bal kost 5 cent.",
        "Psycholoog Daniel Kahneman beschrijft twee manieren van denken. Systeem 1 is snel, automatisch en moeiteloos. Systeem 2 is traag, kost moeite en rekent. Systeem 1 geeft een antwoord dat goed voelt, en systeem 2 is lui en controleert het vaak niet.",
        "Meestal gaat dat prima. Je kunt niet over alles nadenken. De kunst is om te herkennen wanneer je antwoord te makkelijk kwam." },
      k = "Kwam het antwoord vanzelf? Reken het dan één keer na." },
    { t = "Zoeken naar gelijk", p = {
        "Je denkt dat volle maan voor onrust in de klas zorgt. Elke keer dat het klopt, valt het op. Is het rustig bij volle maan, of onrustig zonder, dan denk je niet aan de maan. Zo krijg je altijd gelijk.",
        "Dit heet bevestigingsvertekening (confirmation bias): we zoeken, onthouden en geloven vooral wat past bij wat we al dachten.",
        "Het beste tegenmiddel komt van wetenschapsfilosoof Karl Popper: vraag niet wat je idee ondersteunt, maar wat het zou weerleggen. Zoek dan juist daarnaar. Blijft het idee overeind, dan pas ben je iets opgeschoten." },
      v = "Vier kaarten: A, K, 4, 7. Regel: staat er een klinker op de ene kant, dan staat er een even getal op de andere. Welke draai je om? A en 7. De 4 bewijst niets, want ook een medeklinker mag een even getal hebben.",
      k = "Zoek naar wat je ongelijk zou geven." },
    { t = "Ankers", p = {
        "'Was Gandhi ouder of jonger dan 140 toen hij stierf? Hoe oud werd hij?' Mensen die deze vraag krijgen, schatten hoger dan mensen die eerst '9' horen. Beide getallen zijn onzin en toch trekken ze aan je schatting. (Hij werd 78.)",
        "Het eerste getal werkt als een anker: je schuift er vanaf, maar niet ver genoeg. Dat werkt bij een onderhandeling over salaris, bij een doorgestreepte prijs in de winkel, en bij een tweede corrector die het eerste cijfer al ziet.",
        "Bedenk daarom zelf een getal voordat je dat van een ander hoort." },
      k = "Het eerste getal stuurt je, ook als het nergens op slaat. Maak eerst je eigen schatting." },
    { t = "Wat makkelijk te binnen schiet", p = {
        "Wat is gevaarlijker: haaien of koeien? Aan een haai denk je meteen, en toch vallen er per jaar meer doden door koeien.",
        "Hoe makkelijker je een voorbeeld bedenkt, hoe vaker je denkt dat het voorkomt. Dat is de beschikbaarheidsheuristiek. Nieuws maakt dat erger: nieuws gaat over wat zeldzaam is. Een vliegramp haalt de voorpagina, de dagelijkse verkeersdoden niet.",
        "Daardoor schatten mensen misdaad, terreur en rampen vaak te hoog in, en saaie gevaren te laag." },
      k = "Vaak in het nieuws is niet hetzelfde als vaak. Zoek het aantal op." },
    { t = "Zonde van het geld", p = {
        "Je hebt 40 euro betaald voor een concert. Op de avond zelf ben je moe, het regent en je hebt geen zin. Je gaat toch, 'anders is het zonde van het geld'.",
        "Maar die 40 euro ben je kwijt, of je nu gaat of niet. De enige vraag die telt: wat wil je vanavond? Wie doorgaat vanwege wat al is uitgegeven, maakt de fout van de verzonken kosten.",
        "Het speelt ook groot. Het vliegtuig Concorde werd doorgezet toen allang duidelijk was dat het zich niet zou terugverdienen. En hoe meer soldaten er zijn gesneuveld, hoe moeilijker het wordt om een hopeloze oorlog te stoppen: 'dan zijn ze voor niets gestorven'." },
      k = "Kijk vooruit. Wat weg is, mag niet meetellen in je besluit." },
    { t = "Achteraf wist je het al", p = {
        "Na 1914 zagen veel mensen de oorlog ineens aankomen. Na de val van de Muur ook. Maar lees kranten van vlak ervoor en bijna niemand voorspelde het.",
        "Zodra je weet hoe iets afliep, lijkt het logisch en onvermijdelijk. Dat heet wijsheid achteraf (hindsight bias). Je vergeet wat je toen nog niet wist, en oordeelt te hard over mensen die het ook niet konden weten.",
        "Voor geschiedenis is dit de grootste valkuil. Vraag daarom steeds: wat wist deze persoon op dat moment, en welke andere afloop was ook mogelijk?" },
      k = "Dat het zo liep, betekent niet dat het zo moest lopen." },
},
qs = {
    { "f.01", 1, "Vijf machines maken in vijf minuten vijf onderdelen. Hoe lang doen honderd machines over honderd onderdelen?", "5 minuten", { "100 minuten", "20 minuten", "1 minuut" }, "Elke machine doet vijf minuten over één onderdeel. Honderd machines maken er dus honderd in dezelfde vijf minuten." },
    { "f.02", 1, "Waterlelies verdubbelen elke dag. Na 48 dagen is het meer vol. Na hoeveel dagen was het half vol?", "47 dagen", { "24 dagen", "36 dagen", "12 dagen" }, "De dag voor vol was het de helft. 24 voelt goed, omdat je snel de helft van 48 pakt." },
    { "f.03", 1, "Je haalt iemand in die op de tweede plaats loopt. Op welke plaats loop jij nu?", "Tweede", { "Eerste", "Derde", "Vierde" }, "Je neemt zijn plaats over. De nummer één loopt nog steeds voor je." },
    { "f.04", 2, "Regel: 'wie alcohol drinkt, is 18 of ouder'. Je ziet: een bierdrinker, een coladrinker, iemand van 30 en iemand van 16. Wie controleer je?", "De bierdrinker en de zestienjarige", { "De bierdrinker en de dertigjarige", "De coladrinker en de zestienjarige", "Alleen de bierdrinker, verder niemand" }, "Alleen zij kunnen de regel breken. Dit is hetzelfde raadsel als met de kaarten A, K, 4 en 7, maar met mensen gaat het veel makkelijker." },
    { "f.05", 2, "Welke vraag helpt het best tegen bevestigingsvertekening?", "Wat zou ik zien als ik ongelijk heb?", { "Wie is het nog meer met mij eens?", "Hoe vaak heb ik al gelijk gehad?", "Waarom ziet niemand anders dit?" }, "Zo zoek je gericht naar tegenbewijs, in plaats van nog meer bevestiging." },
    { "f.06", 3, "Een winkel zet naast de jas van 200 euro een jas van 900 euro. Waarom?", "De dure jas laat de andere goedkoop lijken", { "De dure jas wordt daardoor vaker verkocht", "De winkel moet wettelijk een keuze bieden", "De klant ziet zo het verschil in kwaliteit" }, "Het hoge bedrag werkt als anker. 200 euro voelt ineens redelijk." },
    { "f.07", 4, "Na een vliegramp gaan veel mensen liever met de auto. Wat is het gevolg?", "Er vallen waarschijnlijk meer doden in het verkeer", { "Er vallen waarschijnlijk minder doden in totaal", "Er vallen waarschijnlijk meer vliegtuigen uit de lucht", "Er verandert waarschijnlijk niets aan het aantal doden" }, "Per kilometer is autorijden veel gevaarlijker. Na 11 september 2001 is dit in de Verenigde Staten ook gezien." },
    { "f.08", 5, "Je kijkt een uur naar een slechte film van twee uur. Waarom zou je wegzappen?", "Het eerste uur krijg je toch niet terug", { "Het tweede uur wordt vanzelf slechter", "Het eerste uur was zo slecht nog niet", "Het tweede uur kun je later nog kijken" }, "Het enige wat je nog kunt kiezen is hoe je het komende uur besteedt." },
    { "f.09", 5, "Welke zin verraadt verzonken kosten?", "We zijn al zo ver, nu moeten we door", { "We weten te weinig, laten we wachten", "We zijn het oneens, laten we stemmen", "We hebben haast, laten we beginnen" }, "Hoe ver je bent, zegt niets over of de rest de moeite waard is." },
    { "f.10", 6, "'Iedereen had de Eerste Wereldoorlog kunnen zien aankomen.' Welke denkfout is dit?", "Wijsheid achteraf", { "Het ankereffect", "Verzonken kosten", "De gokkersdrogreden" }, "Wie de afloop kent, vindt die vanzelfsprekend. In juli 1914 gingen veel leiders gewoon op vakantie." },
} },

{ key = "d", name = "Drogredenen", sub = "Argumenten die alleen maar goed klinken",
secs = {
    { t = "De man of de bal", p = {
        "Een argument is goed of slecht, wie het ook uitspreekt. Wie in plaats van het argument de persoon aanvalt, speelt op de man: ad hominem.",
        "Er zijn een paar smaken. Rechtstreeks: 'Jij bent dom.' Verdacht maken: 'Dat zeg je alleen omdat je er geld aan verdient.' En de jij-bak (tu quoque): 'Jij vliegt zelf ook.' Dat laatste kan waar zijn en toch niets zeggen over de vraag of vliegen slecht is voor het klimaat.",
        "Let op: soms telt de persoon wel. Als iemand zegt dat je hem moet geloven omdat hij arts is, mag je vragen of hij echt arts is. Belangen mag je noemen als reden om beter te controleren, niet als bewijs dat het onwaar is." },
      k = "Een hypocriet kan gelijk hebben. Beoordeel wat er gezegd wordt." },
    { t = "De stroman", p = {
        "'Ik vind dat defensie iets minder geld kan krijgen.' 'Dus jij wilt Nederland weerloos maken?' Nee, dat zei niemand. Er is een pop van stro neergezet die makkelijker omver te duwen is.",
        "De stropopredenering verdraait of overdrijft een standpunt en valt dan die versie aan. Je herkent hem aan 'dus jij vindt dat...' gevolgd door iets wat je niet herkent.",
        "Het tegenovergestelde is de sterkste versie (soms steelman genoemd): vat het standpunt van de ander zo goed samen dat hij zegt: 'Ja, precies.' Reageer dan pas. Dat is lastiger, en het enige waar een debat beter van wordt." },
      k = "Vat eerst samen wat de ander echt zegt. Herkent hij zich erin, dan mag je aanvallen." },
    { t = "Vals dilemma en hellend vlak", p = {
        "Vals dilemma: 'Je bent voor ons of tegen ons.' Er worden twee keuzes gegeven terwijl er meer zijn. Je kunt ook het doel delen en het middel afwijzen.",
        "Hellend vlak: 'Als we dit toestaan, mag straks alles.' Er wordt een reeks gevolgen geschetst zonder te laten zien dat de ene stap echt tot de volgende leidt.",
        "Een hellend vlak is niet altijd een drogreden. Soms is er echt een mechanisme: een uitzondering kan een precedent scheppen voor de rechter. Vraag dus steeds: waarom zou die volgende stap volgen, en kunnen we onderweg stoppen?" },
      k = "Bij een dilemma: is er een derde weg? Bij een hellend vlak: waarom zou stap twee volgen?" },
    { t = "Samen is niet hetzelfde als daardoor", p = {
        "Als er meer ijs wordt verkocht, verdrinken er meer mensen. IJs is niet gevaarlijk: op warme dagen gebeurt allebei vaker.",
        "Als A en B samen voorkomen (correlatie), zijn er vier mogelijkheden. A veroorzaakt B. B veroorzaakt A. Iets anders, C, veroorzaakt beide. Of het is toeval.",
        "Kinderen die veel gamen halen lagere cijfers. Door het gamen? Of gamen ze omdat school niet lukt? Of speelt thuis iets wat beide verklaart? Alleen een goed experiment of heel slim vergelijken geeft antwoord.",
        "Verwant is post hoc: erna, dus erdoor. 'Ik nam een vitaminepil en was na een week van mijn verkoudheid af.' Dat was je zonder pil ook." },
      k = "Vraag bij elk verband: kan het andersom zijn, zit er iets achter, of is het toeval?" },
    { t = "Rondjes draaien en leunen op gezag", p = {
        "Cirkelredenering: de conclusie zit al in het argument. 'Hij is betrouwbaar, want hij zegt altijd de waarheid.' 'Het staat in het boek, en het boek heeft gelijk, want dat staat erin.'",
        "Beroep op autoriteit: 'Een hoogleraar zegt het.' Dat is redelijk als hij erover gaat, de meeste vakgenoten het eens zijn en er bewijs achter zit. Het is een drogreden als hij spreekt over iets buiten zijn vak.",
        "Beroep op de massa: 'Miljoenen mensen kunnen het niet mis hebben.' Dat kunnen ze wel.",
        "Bewijslast omdraaien: 'Bewijs jij maar eens dat het niet zo is.' Wie iets beweert, moet het onderbouwen." },
      k = "Gezag en aantallen zijn hooguit een aanwijzing. Vraag naar het bewijs erachter." },
},
qs = {
    { "d.01", 1, "'Jij eet zelf vlees, dus jouw verhaal over dierenleed slaat nergens op.' Welke drogreden?", "De jij-bak", { "De stroman", "Het hellend vlak", "De cirkelredenering" }, "Dat iemand zich niet aan zijn eigen advies houdt, zegt niets over of het advies klopt." },
    { "d.02", 2, "'De minister wil meer toetsen.' 'Hij wil van kinderen dus robots maken.' Welke drogreden?", "De stroman", { "De jij-bak", "Het vals dilemma", "Het beroep op de massa" }, "Het standpunt wordt verdraaid tot iets wat makkelijk aan te vallen is." },
    { "d.03", 2, "Hoe maak je een stroman onmogelijk?", "Vat het standpunt samen tot de ander zich erin herkent", { "Herhaal je eigen standpunt tot de ander het snapt", "Noem de ergste gevolgen van wat de ander zou willen", "Vraag de ander waarom hij dit eigenlijk zo graag wil" }, "Pas als je de sterkste versie bestrijdt, zegt je kritiek iets." },
    { "d.04", 3, "'Of we bouwen kerncentrales, of we zitten in het donker.' Welke drogreden?", "Het vals dilemma", { "Het hellend vlak", "De jij-bak", "De cirkelredenering" }, "Er zijn meer mogelijkheden: besparen, wind, zon, opslag, import, of een mix." },
    { "d.05", 3, "Wanneer is een hellend vlak geen drogreden?", "Als wordt uitgelegd waarom elke stap uit de vorige volgt", { "Als de laatste stap zo erg is dat niemand hem wil", "Als veel mensen bang zijn voor de laatste stap", "Als de eerste stap al een keer eerder is gezet" }, "Het gaat om het mechanisme ertussen. Zonder dat is het alleen een angstbeeld." },
    { "d.06", 4, "Steden met meer politie hebben meer misdaad. Wat is de waarschijnlijkste uitleg?", "Waar meer misdaad is, komt meer politie", { "Waar meer politie is, komt meer misdaad", "Politie en misdaad zijn per ongeluk gelijk", "Misdadigers wonen het liefst bij de politie" }, "De oorzaak loopt andersom. En grote steden hebben van allebei meer." },
    { "d.07", 4, "Landen waar veel chocola wordt gegeten, winnen meer Nobelprijzen. Waardoor komt dat het eerst in aanmerking?", "Rijke landen hebben meer van allebei", { "Chocola maakt de hersenen actiever", "Winnaars vieren het met chocola", "Nobelprijzen trekken fabrikanten aan" }, "Een derde factor, welvaart, verklaart zowel goede universiteiten als dure chocola." },
    { "d.08", 5, "'Hij liegt nooit, dat heeft hij me zelf verteld.' Welke drogreden?", "De cirkelredenering", { "Het beroep op de massa", "De stroman", "Het hellend vlak" }, "Je moet al geloven dat hij niet liegt om zijn uitspraak als bewijs te kunnen gebruiken." },
    { "d.09", 5, "Wanneer is een beroep op een deskundige redelijk?", "Als hij over zijn eigen vak praat en vakgenoten het eens zijn", { "Als hij beroemd is en vaak in praatprogramma's te zien is", "Als hij het met je eens is en het goed kan uitleggen", "Als hij een hoge titel heeft, ook al is het een ander vak" }, "Niemand kan alles zelf uitzoeken. Vertrouwen op kennis is redelijk, zolang het de juiste kennis is." },
    { "d.10", 5, "'Bewijs maar dat er geen complot is.' Wat gaat hier mis?", "De bewijslast wordt omgedraaid", { "De oorzaak wordt omgedraaid", "De persoon wordt aangevallen", "De keuze wordt te klein gemaakt" }, "Wie beweert dat er een complot is, moet dat onderbouwen. Het tegendeel bewijzen is vaak onmogelijk." },
} },

{ key = "l", name = "Logica", sub = "Wat volgt waaruit?",
secs = {
    { t = "Geldig of waar", p = {
        "Alle vissen kunnen vliegen. Nemo is een vis. Dus Nemo kan vliegen. Deze redenering is geldig, en toch onzin.",
        "Geldig betekent: als de uitgangspunten (premissen) waar zijn, moet de conclusie ook waar zijn. Het gaat om de vorm. Hier klopt de vorm, maar de eerste premisse is onwaar.",
        "Andersom kan ook. Alle honden zijn dieren. Mijn kat is een dier. Dus mijn kat is geen hond. Alles is waar en toch volgt het er niet uit.",
        "Een redenering is pas goed als ze geldig is en de premissen waar zijn. Bij een discussie kun je dus op twee plekken prikken: klopt het uitgangspunt, en volgt de conclusie?" },
      k = "Geldig gaat over de vorm, waar over de inhoud. Je hebt ze allebei nodig." },
    { t = "Als dit, dan dat", p = {
        "Als het regent, wordt de straat nat. Hiermee kun je twee dingen goed doen en twee fout.",
        "Goed: het regent, dus de straat is nat (modus ponens). Goed: de straat is droog, dus het regent niet (modus tollens).",
        "Fout: de straat is nat, dus het regent. Er kan ook een auto zijn gewassen. Fout: het regent niet, dus de straat is droog. Zelfde reden.",
        "Die twee fouten maken we elke dag. 'Als je hard leert, haal je een voldoende. Hij haalde een onvoldoende, dus hij leerde niet hard.' Dat volgt wel. 'Hij haalde een voldoende, dus hij leerde hard.' Dat volgt niet." },
      k = "Van de eerste helft naar de tweede mag. Van 'niet de tweede' naar 'niet de eerste' ook. Terug mag niet." },
    { t = "Noodzakelijk en voldoende", p = {
        "Een noodzakelijke voorwaarde moet vervuld zijn, anders lukt het niet. Zuurstof is noodzakelijk voor vuur. Maar met alleen zuurstof brandt er nog niets.",
        "Een voldoende voorwaarde is genoeg om het te laten gebeuren. Onthoofding is voldoende om te overlijden, maar niet noodzakelijk: het kan ook anders.",
        "Je kwam dit tegen bij Locke: herinnering is volgens hem allebei. In het dagelijks leven worden ze vaak verward. 'Je moet een diploma hebben voor deze baan' betekent niet dat je met een diploma de baan krijgt." },
      v = "Trefwoorden: 'alleen als' wijst op noodzakelijk, 'als' op voldoende. Je slaagt alleen als je alle vakken hebt afgesloten (noodzakelijk). Als je 65 bent krijg je korting (voldoende).",
      k = "Noodzakelijk: zonder dit niet. Voldoende: met dit zeker." },
    { t = "Ridders en schurken", p = {
        "Op een eiland wonen ridders, die altijd de waarheid spreken, en schurken, die altijd liegen. Je komt A en B tegen. A zegt: 'Wij zijn allebei schurken.' Wat zijn ze?",
        "Neem aan dat A een ridder is. Dan is het waar dat ze allebei schurk zijn, dus is A een schurk. Dat spreekt zichzelf tegen. Dus A is een schurk, en zijn uitspraak is onwaar: ze zijn niet allebei schurk. Dus is B een ridder.",
        "Deze manier heet bewijs uit het ongerijmde: neem aan dat iets waar is, redeneer door, en loop je vast, dan was de aanname fout. Zo werk je ook bij een moeilijke sudoku en bij het kraken van een code." },
      k = "Probeer een mogelijkheid uit. Loop je vast, streep haar weg. Wat overblijft, is het." },
},
qs = {
    { "l.01", 1, "Alle politici zijn mensen. Sommige mensen liegen. Dus sommige politici liegen. Is dit geldig?", "Nee, het volgt niet uit de premissen", { "Ja, want de conclusie is vast en zeker waar", "Ja, want beide premissen zijn allebei waar", "Nee, want de eerste premisse is niet waar" }, "De mensen die liegen kunnen in theorie allemaal geen politicus zijn. De conclusie kan waar zijn, maar volgt hier niet uit." },
    { "l.02", 1, "Wanneer is een redenering geldig?", "Als ware premissen een ware conclusie afdwingen", { "Als de conclusie door iedereen wordt geaccepteerd", "Als alle premissen en de conclusie waar zijn", "Als er geen enkele drogreden in voorkomt" }, "Het gaat om het verband tussen premissen en conclusie, niet om of ze waar zijn." },
    { "l.03", 2, "Als Jan thuis is, brandt het licht. Het licht brandt. Wat weet je?", "Niets zeker over Jan", { "Jan is zeker thuis", "Jan is zeker niet thuis", "Jan heeft het licht aangedaan" }, "Het licht kan ook om een andere reden branden. Zou het uit zijn, dan wist je wel iets: Jan is niet thuis." },
    { "l.04", 2, "Als de wet is aangenomen, staat hij in het Staatsblad. Hij staat er niet in. Wat volgt?", "De wet is niet aangenomen", { "De wet is wel aangenomen", "De wet wordt nog aangenomen", "Er volgt helemaal niets uit" }, "Modus tollens: niet de tweede helft, dus ook niet de eerste." },
    { "l.05", 3, "Achttien jaar zijn is om in Nederland te mogen stemmen voor de Tweede Kamer", "noodzakelijk, niet voldoende", { "voldoende, niet noodzakelijk", "noodzakelijk en voldoende", "noodzakelijk noch voldoende" }, "Zonder achttien te zijn mag je niet. Maar je hebt ook de Nederlandse nationaliteit nodig." },
    { "l.06", 3, "'Alleen als je oefent, word je beter.' Wat betekent dit?", "Zonder oefenen word je niet beter", { "Met oefenen word je zeker beter", "Wie niet beter wordt, oefent niet", "Wie oefent, hoeft niets anders" }, "'Alleen als' geeft een noodzakelijke voorwaarde. Het belooft niet dat oefenen genoeg is." },
    { "l.07", 4, "Op het eiland van ridders (waarheid) en schurken (liegen) zegt A: 'Minstens één van ons tweeën is een schurk.' Wat zijn A en B?", "A is ridder, B is schurk", { "A is schurk, B is ridder", "Ze zijn allebei schurk", "Ze zijn allebei ridder" }, "Was A een schurk, dan was de zin waar, en dat kan een schurk niet zeggen. Dus A is een ridder, de zin is waar, en de schurk moet B zijn." },
    { "l.08", 4, "Een weg splitst. De ene kant leidt naar huis. Er staat één bewoner, ridder of schurk. Welke ene vraag brengt je thuis?", "Wat zou je zeggen als ik vroeg of links naar huis gaat?", { "Ben jij een ridder of ben jij misschien een schurk?", "Is het waar dat ridders altijd de waarheid spreken?", "Gaat de linkerweg naar huis, ja of nee, en lieg je?" }, "Een ridder antwoordt gewoon juist. Een schurk zou liegen op de binnenste vraag en liegt daar weer over. Twee keer liegen levert de waarheid op." },
    { "l.09", 4, "Drie dozen: appels, peren en gemengd. Alle drie de etiketten zitten verkeerd. Je mag één vrucht uit één doos pakken. Uit welke?", "Uit de doos met het etiket gemengd", { "Uit de doos met het etiket appels", "Uit de doos met het etiket peren", "Het kan niet met maar één vrucht" }, "Die doos is niet gemengd, dus één vrucht vertelt alles. Is het een appel, dan is het de appeldoos. Omdat elk etiket fout is, liggen de andere twee dan ook vast." },
} },
}
