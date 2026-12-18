extends RefCounted
## Original enamel illustrations shared by the supply gates, item slot and
## pre-race card. Bake each tiny vector drawing once, including a mip chain.

const FRAME := """
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128" stroke-linejoin="round" stroke-linecap="round">
<defs>
<linearGradient id="brass" x1="17%" y1="0%" x2="84%" y2="100%">
 <stop stop-color="#fffbd7" offset="0"/><stop stop-color="#ffcd65" offset=".23"/>
 <stop stop-color="#b45020" offset=".47"/><stop stop-color="#ffd66e" offset=".72"/>
 <stop stop-color="#b45624" offset=".96"/>
</linearGradient>
<linearGradient id="enamel" x1="20%" y1="0%" x2="69%" y2="100%">
 <stop stop-color="#{top}" offset="0"/><stop stop-color="#{base}" offset="1"/>
</linearGradient>
</defs>
<circle cx="64" cy="64" r="63.6" fill="#221931"/>
<circle cx="64" cy="64" r="60.8" fill="url(#brass)"/>
<circle cx="64" cy="63" r="56.7" fill="#fff2bd"/>
<circle cx="64" cy="63" r="52" fill="#231935"/>
<circle cx="64" cy="64" r="49.9" fill="url(#enamel)"/>
<path fill="#fff3cb" opacity=".13" d="M18 59Q25 17 69 17Q91 18 101 37Q68 27 18 59Z"/>
{art}
<path d="M29 22Q44 8 68 8" stroke="#fffce0" stroke-width="3" fill="none"/>
</svg>
"""

const CANOPY := """
<path fill="#09483f" stroke="#073834" stroke-width="6" d="M64 104Q31 91 26 48Q51 46 64 28Q77 46 102 48Q97 91 64 104Z"/>
<path fill="#54d4a2" stroke="#e9ffd7" stroke-width="4" d="M64 102Q31 87 28 47Q51 44 64 28Q77 44 100 47Q97 87 64 102Z"/>
<path fill="#238464" d="M64 97Q90 83 95 51Q80 48 64 34Z"/>
<path fill="#205c31" stroke="#17583d" stroke-width="5" d="M64 92V62C44 50 52 35 64 22C81 37 84 51 64 62Q75 49 102 47Q98 73 69 74L64 92Q60 76 55 75Q30 71 26 47Q53 50 64 62Z"/>
<path fill="#e6fe7c" d="M64 62Q38 48 64 22Q89 45 64 62Z"/>
<path fill="#77df50" d="M64 62L64 22Q89 45 64 62Z"/>
<path fill="#97ef4c" d="M61 73Q31 74 26 47Q55 46 61 73ZM67 73Q98 73 102 47Q72 46 67 73Z"/>
<path fill="#36b659" d="M61 73Q31 74 26 47L61 73M67 73Q98 73 102 47Z"/>
<path d="M64 87V43M64 77L39 57M64 77L89 57" fill="none" stroke="#fffcd6" stroke-width="5"/>
"""

const FIREFLY := """
<path fill="#ffcf42" opacity=".28" d="M64 54L84 87L64 108L43 87Z"/>
<path d="M64 44Q61 34 51 28M64 44Q67 34 77 28" fill="none" stroke="#ffce4e" stroke-width="4"/>
<g fill="#fffedf">
 <circle cx="51" cy="28" r="4"/><circle cx="77" cy="28" r="4"/>
 <path d="M39 81L42 87L48 90L42 92L39 99L37 92L30 90L37 87ZM89 78L91 82L96 84L91 86L89 91L87 86L82 84L87 82Z"/>
</g>
<path fill="#a0f3fb" stroke="#191735" stroke-width="3.4" d="M61 62C5 61 22 17 42 38Q56 49 61 62Q24 89 28 65Q34 53 61 62ZM67 62C123 61 106 17 86 38Q72 49 67 62Q104 89 100 65Q94 53 67 62Z"/>
<path fill="#fff8de" d="M56 58C13 49 27 28 40 40ZM72 58C115 49 101 28 88 40Z"/>
<path d="M64 39C46 41 53 61 54 69Q43 87 64 100Q85 87 74 69C75 61 82 41 64 39Z" fill="#39213e" stroke="#271731" stroke-width="5"/>
<circle cx="64" cy="48" r="10" fill="#ffaf2e"/>
<circle cx="61" cy="45" r="4.1" fill="#fff4ae"/>
<path d="M57 61H71" stroke="#ff9840" stroke-width="5"/>
<path fill="#ffdf35" d="M55 68H73Q84 86 64 99Q44 86 55 68Z"/>
<path fill="#ffffad" d="M59 74H69Q77 85 64 95Q51 85 59 74Z"/>
"""

const SKIPPER := """
<path d="M21 59H44M31 46H55M29 72H52" fill="none" stroke="#ffe0a6" stroke-width="6"/>
<path fill="#251b35" d="M35 66Q35 56 54 39L81 31L100 52L98 67L82 76L50 80Z"/>
<path fill="#4b4b6e" d="M40 65L56 43L78 35L96 53L94 65L81 72L52 76Z"/>
<path fill="#9ebcce" d="M40 65L56 43L78 35L96 53L64 61Z"/>
<path fill="#fff3d9" d="M40 65L56 43L78 35L62 54Z"/>
<path fill="#7693a9" d="M64 61L96 53L81 72L52 76Z"/>
<path d="M29 87Q46 81 59 89Q69 94 77 87Q92 75 103 78L90 86L88 90Q68 105 54 94Q43 87 29 92Z" fill="#ffe69a"/>
<path d="M36 84L28 77L39 80ZM88 79L101 68L97 77ZM74 88L82 79L70 83Z" fill="#fff3bf"/>
"""

const WEED := """
<path fill="none" stroke="#462237" stroke-width="11" d="M63 30Q86 17 99 52Q109 80 80 93Q57 109 36 86Q17 67 35 47ZM36 86Q32 39 75 37Q94 51 80 93Q38 87 35 47Q62 30 99 52Q90 90 38 79"/>
<path fill="none" stroke="#f0a140" stroke-width="7" d="M85 25L52 42Q38 56 38 94M52 43L45 26M94 97Q89 72 58 54Q33 44 25 62M81 92L68 77Q37 55 36 35M77 64Q55 94 28 82M79 88Q99 68 99 39M28 66L45 56M82 71L104 74"/>
<path fill="none" stroke="#ffde72" stroke-width="6" d="M26 70Q23 40 52 35Q99 25 100 70Q93 103 54 99Q29 94 26 70L31 59M94 47Q59 49 52 99M35 88Q79 78 68 22M81 96Q69 57 26 46"/>
<path fill="none" stroke="#fff2b8" stroke-width="4" d="M88 34L84 52L66 70L61 89M48 29L45 53L57 73L84 84M81 57L102 59M35 80L58 64"/>
"""

const GUST := """
<path d="M23 50H69C79 50 77 35 68 37Q61 38 60 44H50C53 22 82 19 87 40Q90 60 67 60H23Z" fill="#fbffea"/>
<path d="M28 66H85C97 66 98 54 89 53L93 43Q109 48 105 63Q102 77 84 77H28Z" fill="#bdfbff"/>
<path d="M38 84H69C80 84 80 101 69 101Q63 101 61 97" fill="none" stroke="#f9fad6" stroke-width="8"/>
<path d="M24 34Q39 27 50 41Q33 48 24 34ZM88 99Q84 83 103 80Q100 96 88 99Z" fill="#dbfa70"/>
"""

const AURORA := """
<path fill="#624bc5" d="M27 51L48 31L80 60L97 36L92 84L78 98L49 72L34 86Z"/>
<path fill="#d6a7ff" d="M27 51L48 31L81 48L97 36L92 71L78 88L49 59L34 79Z"/>
<path fill="#694ece" d="M48 31L81 48L78 82L49 59Z"/>
<path fill="#5effd8" d="M24 56Q42 35 57 43T103 50L100 72Q88 74 77 100L57 84L49 64L34 92Z"/>
<path fill="#17b2ca" d="M49 42Q55 41 71 49L77 100L57 84L49 64Z"/>
<path fill="#adffce" d="M26 67L28 52Q45 36 58 45Q85 57 103 50Q76 68 56 56Q45 50 26 67Z"/>
<path d="M69 16L73 28L84 32L73 36L69 47L65 36L54 32L65 28ZM44 84L47 91L54 94L47 97L44 104L41 97L34 94L41 91Z" fill="#fffbd8"/>
"""

const SUN := """
<path fill="#ffbb26" d="M64 17L71 35L86 25L84 44L104 42L93 58L111 64L93 70L104 86L84 84L86 103L71 93L64 111L57 93L42 103L44 84L24 86L35 70L17 64L35 58L24 42L44 44L42 25L57 35Z"/>
<path fill="#fff58b" d="M64 17L69 45L86 25L77 49L104 42L83 58L111 64L84 70L104 86L77 79L86 103L69 83L64 111L59 83L42 103L51 79L24 86L44 70L17 64L44 58L24 42L51 49L42 25L59 45Z"/>
<circle cx="64" cy="64" r="26" fill="#fb8c13"/>
<circle cx="64" cy="63" r="22" fill="#fff379"/>
<path fill="#fffcdc" d="M64 41Q82 41 84 60Q71 52 57 67Q45 77 42 64Q42 46 64 41Z"/>
"""

# The road shows one enamel pin. This face is never a held item.
const MYSTERY := 7
const QUESTION := """
<path fill="#10475b" d="M16 75L33 60L42 70L62 57L84 76L99 58L112 72L108 82L91 97L45 99L21 85Z"/>
<path fill="#238c8a" d="M16 76L40 68L69 91L86 77L110 72Q103 107 64 113Q31 111 16 76"/>
<path fill="#073644" d="M23 91L32 78L28 78L36 65L43 79L40 79L49 92L43 92L55 106L79 98L85 91L81 91L93 74L89 74L97 62L104 75L101 75L106 83Q93 111 64 113Q41 113 23 91"/>
<path fill="#ffdf78" d="M29 44L31 51L37 53L31 55L29 62L27 55L21 53L27 51ZM96 34L98 41L105 43L98 45L96 52L94 45L88 43L94 41ZM87 75L88 79L92 80L88 81L87 86L86 81L82 80L86 79Z"/>
<g fill="none" stroke="#082536" stroke-width="23">
<path d="M46 47C48 27 84 24 84 45C84 63 63 60 63 75"/>
<circle cx="63" cy="96" r="1"/>
</g>
<g fill="none" stroke="#fcb84c" stroke-width="16">
<path d="M46 46C48 26 84 23 84 44C84 62 63 59 63 74"/>
<circle cx="63" cy="94" r="1"/>
</g>
<g fill="none" stroke="#fff9d6" stroke-width="15">
<path d="M46 43C48 23 84 20 84 41C84 59 63 56 63 71"/>
<circle cx="63" cy="91" r="1"/>
</g>
"""

const NAMES := ["Canopy", "Firefly Trail", "Gust", "Stone Skipper", "Tumbleweed", "Aurora Run", "Sunburst"]
const ART := [CANOPY, FIREFLY, GUST, SKIPPER, WEED, AURORA, SUN]
const TOP := ["119968", "6042a1", "24d7d8", "fa8651", "a44326", "253982", "ff6727"]
const BASE := ["03423d", "211743", "175199", "912938", "502136", "35164e", "bc2438"]
const COLORS := ["63e396", "ffdc55", "78dcff", "ff7551", "eda05a", "ae85ff", "ffae34"]
static var _cache := {}

static func ink(id: int) -> Color:
	return Color("69f8d5") if id == MYSTERY else Color(COLORS[id])

static func image(id: int) -> Image:
	var design := {"art": QUESTION, "top": "118f86", "base": "08273c"} if id == MYSTERY else {
		"art": ART[id], "top": TOP[id], "base": BASE[id]}
	var svg := FRAME.format(design)
	var pic := Image.new()
	var err := pic.load_svg_from_string(svg, 2.0)
	if err != OK:
		push_error("Cannot draw supply badge %s" % id)
	else:
		pic.fix_alpha_edges()
		pic.generate_mipmaps()
	return pic

static func texture(id: int) -> Texture2D:
	if not _cache.has(id):
		_cache[id] = ImageTexture.create_from_image(image(id))
	return _cache[id]
