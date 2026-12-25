class_name NpcLines
extends RefCounted
## Sprüche der Leute in Saint Leonard (Kärntner Einschlag). Werden als Sprechblase gezeigt.

const LINES := {
	"Tschauli": ["Griaß di! A Bier geht imma — de Bibi zapft drinnen scho.", "Wanns Gasthaus zuasperrt, wo sauf ma dann?", "Da Inspektor Kasche kann mi gern haben.", "Hearst, du riachst noch Pulverdampf!", "Heit is a guater Tag zum Bleiben."],
	"Wirtin Bibi": ["Griaß di! Setz di her, wos darf's sein?", "Da Tschauli redt draußen wieder mehr, ois er hacklt.", "A frisches Bier oder a Wurstsemmel?", "Solang i do steh, sperrt uns da Kasche ned zua!"],
	"Kommandant Freddy Galle": ["Bei uns brennt nur da Schnaps.", "Pokern? Do? Na, nie. ... Ab zwanzig Uhr.", "Wer am lautesten is, holt de Polizei.", "Des Löschauto fahrt eh nimma, oba es schaut guat aus.", "Prost, Kameraden!"],
	"Tankwart Dejan": ["Volltanken? Oder nur a Bier?", "De Zigaretten san fia di heit billiger. Nein, doch ned.", "I hob nix gsehn, i hob nix ghört.", "Hast a Mutprobe gfällig?"],
	"Tankwart Willy": ["Volltanken? Oder brauchst a Jause für unterwegs?", "Gute Fahrt Richtung Villach — pass aufn Kasche auf!", "A Reservekanister im Kofferraum schadet nie."],
	"Fleischer Franz": ["Schee frisches Wildbret!", "Na, wieder an Rehbock?", "De Keilerwaffen nimm i a.", "Blut an da Jacke steht da guat."],
	"Mechaniker Köstenbaumer": ["Mehr Stollen, mehr Spaß.", "Wer ko, der ko. Wer ned ko, braucht a Seilwinde.", "Den Auspuff hört ma bis Villach!", "Gib Gas, i repariers eh."],
	"Kassiererin Susi": ["Haben Sie eine Kundenkarte?", "Zucker und Hefe? Backen Sie was?", "Schönen Tag noch!"],
	"Büchsenmacher Toni": ["Waidmannsheil!", "Ruhig atmen, dann triffst a.", "Patronen san ka Spielzeug. Außer für di."],
	"Bauhaus-Verkäufer Kinke": ["Wenn's um Kessel geht ... äh, um Ihr Zuhause!", "Hochstand im Angebot!"],
	"Polizei": ["Fahrzeugkontrolle, bitte anhalten.", "Haben Sie was getrunken?", "Schöner Tag, gell?"],
	"Inspektor Kasche": ["Strafen zahlen ist auch eine Bürgerpflicht.", "Führerschein und Zulassungsschein, bitte.", "I schau mir des Gasthaus Pirtscher ganz genau an."],
	"Hubert": ["Waidmannsheil! Gegen den Wind pirschen, sonst siehst nix.", "Wannst a richtiger Jäger werden willst, frag mi einfach.", "Oben im Südwald san wieder starke Hirsche unterwegs.", "Ruhe beim Abdrücken — dann passt da Schuss."],
	"Otto vom Berg": ["Droben am Krainberg liegt scho wieder da Nebel.", "Richtung Wurzenpass brauchst gscheite Reifen, sonst bleibst stecken.", "Wannst amal hoch kommst zu meiner Hütte, bring a Bier mit!", "Im tiefen Bergwald hörst ka Polizei, nur de Hirsche."],
	"Nolte": ["Griaß di! Des is mein Reich — a echter Brand braucht Geduld und gscheite Maische.", "Z'viel Hitz' am Kessel und da Kasche sieht de Rauchwolke bis Villach!", "Erst sauber ansetzen, langsam brennen, dann am Abfülltisch abfüllen — so macht ma des.", "Vorm Wohnwagen steh i immer, wannst was übers Schnapsbrennen lernen willst."],
	"": ["Servus!", "Griaß enk!", "Heast, schiaß ma ned in de Hendln!", "Is des Ihr Pickup? Der is ja voller Matsch!", "Wos is des fia a Gestank? Ah, Schnaps."],
}


const REACTIONS := {
	"shot": [
		"Heast, wer schiaßt denn do?!",
		"Deckung! Bist narrisch?!",
		"Jesses Maria, a Schuss!",
		"Pass auf mit der Büchsn!",
	],
	"horn": [
		"I hör di eh, brauchst ned hupen!",
		"Heast, des is ka Autobahn!",
		"Ruhig Blut, i steh eh ned auf da Straßn!",
	],
	"burp": [
		"Mahlzeit! War wohl a guats Bier.",
		"Na servas, gsundheit!",
		"Feine Manieren hast du...",
	],
	"rain": [
		"Sauwetter heit, da wirst waschlnass.",
		"Bei dem Regen bleibst am besten im Gasthaus.",
		"Puh, des schüttet wieder ordentlich.",
	],
	"night": [
		"Spät unterwegs heit, pass auf im Wald.",
		"Dunkel is wordn — hast a Taschenlampn?",
		"Nachts san de Viecher besonders scheu.",
	],
}


static func pick(npc_name: String, rng: RandomNumberGenerator) -> String:
	var list: Array = LINES.get(npc_name, LINES[""])
	return list[rng.randi() % list.size()]


static func pick_reaction(kind: String, rng: RandomNumberGenerator) -> String:
	var list: Array = REACTIONS.get(kind, LINES[""])
	return str(list[rng.randi() % list.size()])


static func pick_ambient(npc_name: String, weather: String, is_night: bool, rng: RandomNumberGenerator) -> String:
	if weather == "rain" and rng.randf() < 0.25:
		return pick_reaction("rain", rng)
	if is_night and rng.randf() < 0.25:
		return pick_reaction("night", rng)
	return pick(npc_name, rng)
