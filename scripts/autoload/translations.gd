class_name Translations
## German and English texts. The German text in the code is the key, so a new
## visible text only needs a line here. Labels, buttons and Label3D translate
## themselves; texts with values need tr("... %d") % value.

const LANGUAGES := {"de": "Deutsch", "en": "English"}

const EN := {
	# menu
	"Eine mutige Katze erobert Stadt & Park": "A brave cat takes over the city & the park",
	"Spielen": "Play",
	"Musik: An": "Music: On",
	"Musik: Aus": "Music: Off",
	"FPS: An": "FPS: On",
	"FPS: Aus": "FPS: Off",
	"Grafik: %s": "Graphics: %s",
	"Sprache: %s": "Language: %s",
	"Niedrig": "Low",
	"Mittel": "Medium",
	"Hoch": "High",
	"Ultra": "Ultra",
	"Lizenzen": "Licences",
	"Schließen": "Close",
	"Highscore: %d": "High score: %d",
	"Das Spiel ist mit Grafik \"%s\" abgestürzt – jetzt auf \"%s\" gestellt.": "The game crashed with \"%s\" graphics – now set to \"%s\".",
	"Joystick links: laufen  •  rechts wischen: umschauen  •  Pfote: springen  •  Krallen: kratzen  •  Zähne: beißen  •  Tropfen/Häufchen: Pipi & Kacke\nEnergie sinkt langsam: Fische, Dosenfutter & Streicheln füllen sie auf – leer = 10 s Nickerchen.\nStill sitzen = Passanten kommen zum Streicheln, nichts tun = Kitty döst und tankt Energie. Pipi & Kacke vertreiben Leute und Hunde!\nDer Hund will nur spielen – bleib bei ihm! Kratzen oder Beißen macht ihn kurz sauer. Zu viel Ärger mit Passanten ruft den Tierfänger.\nAuf Autos achten!":
		"Left joystick: walk  •  swipe on the right: look around  •  paw: jump  •  claws: scratch  •  teeth: bite  •  drop/pile: pee & poop\nEnergy drops slowly: fish, cat food & petting fill it up – empty = a 10 s nap.\nSit still = passers-by come to pet you, do nothing = Kitty dozes and regains energy. Pee & poop drive people and dogs away!\nThe dog just wants to play – stay with it! Scratching or biting makes it angry for a moment. Too much trouble with passers-by calls the cat catcher.\nWatch out for cars!",
	"Entwickler: Paul Treubrodt  •  Figuren-Skelette: Quaternius (CC0)": "Developer: Paul Treubrodt  •  Character skeletons: Quaternius (CC0)",
	"Lädt …\nBeim ersten Start dauert es etwas länger.": "Loading …\nThe first start takes a little longer.",
	# in-game overlay
	"Pause": "Paused",
	"Weiter": "Continue",
	"Neu starten": "Restart",
	"Hauptmenü": "Main menu",
	"Energie": "Energy",
	"+%d Energie": "+%d energy",
	"Keine Energie mehr!\nKitty macht ein Nickerchen … %d": "Out of energy!\nKitty is taking a nap … %d",
	"Folge dem Pfeil  •  +%d": "Follow the arrow  •  +%d",
	"Aufgabe geschafft!  +%d": "Quest complete!  +%d",
	"Los geht's, BraveKitty!": "Let's go, BraveKitty!",
	"Der Tierfänger kommt!": "The cat catcher is coming!",
	"Erwischt! Zum Glück entwischt...": "Caught! Luckily you slipped away...",
	"Hunger! Such Fisch oder Dosenfutter": "Hungry! Find some fish or cat food",
	"Ausgeschlafen!": "Wide awake again!",
	"Spielen! ♥": "Playtime! ♥",
	# quests
	"Finde den Brunnen im Park": "Find the fountain in the park",
	"Sammle %d Fische am See": "Collect %d fish by the lake",
	"Bleib bei einem Passanten sitzen und lass dich streicheln": "Sit still near a passer-by and let them pet you",
	"Erschrecke %d Enten am See: Spring auf sie zu!": "Scare %d ducks at the lake: jump at them!",
	"Kratz oder beiß %d Fußgänger": "Scratch or bite %d pedestrians",
	"Lauf bis ans Ende des Stegs": "Walk to the end of the pier",
	"Sammle %d Dosen Katzenfutter": "Collect %d cans of cat food",
	"Überquere die Straße: Besuche die Bäckerei": "Cross the road: visit the bakery",
	"Spiel mit dem Hund im Park (bleib bei ihm)": "Play with the dog in the park (stay with it)",
	"Mach eine Pause auf der Parkbank im Nordosten": "Take a break at the park bench in the north-east",
	"Sammle %d Fische": "Collect %d fish",
	"Kratz %d Fußgänger": "Scratch %d pedestrians",
	"Lass dich %d-mal streicheln": "Get petted (%d×)",
	"Spiel %d-mal mit dem Hund": "Play with the dog (%d×)",
	"Zurück zum Brunnen!": "Back to the fountain!",
	"Ab auf den Steg!": "Off to the pier!",
	"Hol dir was bei der Bäckerei!": "Grab a bite at the bakery!",
	"Ab zur Parkbank im Nordosten!": "Off to the park bench in the north-east!",
	# people
	"Aua!": "Ouch!",
	"Hey!": "Hey!",
	"Böse Katze!": "Bad cat!",
	"Iiih!": "Eww!",
	"Lass das!": "Stop that!",
	"Au, meine Wade!": "Ow, my leg!",
	"Die hat mich gebissen!": "It bit me!",
	"Lass mich!": "Leave me alone!",
	"Na warte!": "Just you wait!",
	"Du Mistvieh!": "You little beast!",
	"Komm her!": "Come here!",
	"Pff.": "Pff.",
	"Oh, wie süß!": "Aww, how cute!",
	"Na du?": "Hey there!",
	"Miez miez!": "Here, kitty kitty!",
	"Feines Kätzchen!": "Good kitty!",
	"Oh, eine Katze!": "Oh, a cat!",
	"Na, du Süße?": "Hello, sweetie!",
	"Miez miez, komm her!": "Kitty kitty, come here!",
	"Iiih, Pipi!": "Eww, pee!",
	"Igitt, mein Bein!": "Yuck, my leg!",
	"Bäh, alles nass!": "Ugh, all wet!",
	"Iiih, Kacke!": "Eww, poop!",
	"Igitt, Katzenkacke!": "Yuck, cat poop!",
	"Bäh, das stinkt!": "Ugh, that stinks!",
	"Iiih, nasse Füße!": "Eww, wet feet!",
	"Igitt, eine Pfütze!": "Yuck, a puddle!",
	"Iiih, reingetreten!": "Eww, I stepped in it!",
	"Kacke am Schuh, igitt!": "Poop on my shoe, yuck!",
	"Tierfänger! Stehen bleiben!": "Cat catcher! Stop right there!",
	"Hab dich gleich!": "Almost got you!",
	"Ab ins Tierheim!": "Off to the shelter!",
	"Au! Das gibt Ärger!": "Ow! You'll pay for that!",
	"Hab dich!": "Got you!",
	"Und tschüss!": "Bye-bye!",
	"Mist, entwischt!": "Darn, it got away!",
	# shop signs
	"Bäckerei": "Bakery",
	"Café Luna": "Café Luna",
	"Kiosk": "Kiosk",
	"Pizzeria Roma": "Pizzeria Roma",
	"Apotheke": "Pharmacy",
	"Blumen": "Flowers",
	"Döner": "Kebab",
	"Friseur": "Hairdresser",
	"Supermarkt": "Supermarket",
	"Eis": "Ice cream",
	"Buchladen": "Bookshop",
	"Sushi": "Sushi",
	"Bar 24": "Bar 24",
}


## Registers both languages. German needs its own entry, otherwise Godot would
## fall back to English for it.
static func install() -> void:
	var de := Translation.new()
	de.locale = "de"
	var en := Translation.new()
	en.locale = "en"
	for key: String in EN:
		de.add_message(key, key)
		en.add_message(key, EN[key])
	TranslationServer.add_translation(de)
	TranslationServer.add_translation(en)


## German on German devices, English everywhere else.
static func device_language() -> String:
	return "de" if OS.get_locale_language() == "de" else "en"
