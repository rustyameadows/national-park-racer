extends RefCounted
## Printed ornaments for the route book. All artwork lives at page scale,
## rasterized once at 2x with mipmaps so fine hatching stays quiet on resize.
const CREST := """
<svg xmlns="http://www.w3.org/2000/svg" width="102" height="72" viewBox="0 0 102 72">
 <path d="M46 3A32 32 0 0 1 78 35V42H14V35A32 32 0 0 1 46 3Z" fill="#ffb545"/>
 <path d="M17 22H75L77 27H15ZM14 29H78V35H14ZM14 37H78V45H14Z" fill="#f77837"/>
 <path d="M1 59L29 24L34 29L47 12L61 31L69 21L99 59L64 63L39 71L22 61Z" fill="#142f37"/>
 <path d="M8 55L29 28L34 35L47 17L61 36L69 26L91 55L62 58L39 66L27 56Z" fill="#fff3cf"/>
 <path d="M16 54L28 39L23 50L46 25L42 37L48 34L53 45L69 33L65 44L70 41L81 55L41 64Z" fill="#4aa497"/>
 <path d="M8 56Q29 43 43 48Q61 52 84 46L96 55Q61 54 40 68Q23 58 8 56Z" fill="#153d41"/>
 <path d="M38 66Q39 59 50 57Q59 55 53 53Q50 52 51 51Q54 49 59 49Q52 51 57 52Q65 55 57 57Q47 61 45 64Z" fill="#fff3cf"/>
 <path d="M12 56L17 46L13 47L18 38L15 39L21 27L27 39L24 38L29 47L25 46L30 56ZM69 52L75 40L71 41L76 30L73 31L79 17L86 31L83 30L88 41L84 40L90 53Z" fill="#113139" stroke="#ffda83" stroke-width="1.1"/>
 <path d="M13 59H31M69 59H90M23 63H33M65 63H78" fill="none" stroke="#ffaf40" stroke-width="2.3"/>
</svg>
"""
const SUNSET := """
<svg xmlns="http://www.w3.org/2000/svg" width="490" height="242" viewBox="0 0 490 242">
 <defs>
  <linearGradient id="west" x1="0%" x2="0%" y1="0%" y2="100%">
   <stop stop-color="#fff0a2"/><stop offset=".43" stop-color="#ffb846"/><stop offset=".7" stop-color="#ee6333"/><stop offset="1" stop-color="#c1392c"/>
  </linearGradient>
 </defs>
 <path fill="#46968b" d="M0 186L61 169L80 146L95 141L101 131L121 125L145 95L152 99L164 110L177 102L188 85L193 90L203 96L209 101L230 125L247 115L271 140L295 111L319 130L365 99L401 136L419 113L427 119L451 132L460 149L470 146L490 186Z"/>
 <circle cx="297" cy="115" r="111" fill="url(#west)"/>
 <g fill="#fff5b5">
  <path d="M169 51L235 50L249 54H162Z M125 60L199 57L205 61H127Z M328 83L359 81L376 78L417 79L451 83Z M342 94L406 89L416 94Z"/>
  <path d="M95 141L101 131L121 125L145 95L152 99L164 110L177 102L188 85L193 90L203 96L218 112L196 104L187 95L171 119L160 116L145 103L135 123L128 123Z"/>
 </g>
 <path d="M169 152L186 138L203 137L212 124L247 110L258 96L277 88L289 65L300 69L326 110L339 93L364 130L399 111L412 86L423 99L426 97L463 136L474 135L490 158V194H175Z" fill="#dc6433"/>
 <path d="M195 149L252 116L280 93L289 65L281 84L258 96L247 110L212 124Z M412 86L401 121L371 136L399 111Z" fill="#ffbb62"/>
 <path d="M26 192L68 171L108 134L129 154L163 131L179 135L193 116L217 142L240 152L263 125L309 180L334 164L383 126L401 133L445 102L490 151V212H43Z" fill="#286365"/>
 <path d="M0 192L44 178L83 167L106 171L124 168L167 176L205 168L234 172L270 143L297 166L315 163L338 158L373 169L412 146L439 135L465 124L480 144L490 148V208L422 215H186L116 211L41 203Z" fill="#195157"/>
 <path d="M9 205Q124 181 189 195Q374 193 483 169L489 213L432 207L333 225L191 216Z" fill="#123c42"/>
 <path d="M73 198H220L235 208L92 205L113 203Z M104 213L398 214L353 222L221 219Z M123 225H388L183 231Z M429 201L490 195L482 201Z" fill="#679584"/>
 <path d="M141 224H390L230 228Z M105 202L211 198L219 201Z M391 214H467L431 218Z" fill="#ffd27a"/>
</svg>
"""
const DAWN := """
<svg xmlns="http://www.w3.org/2000/svg" width="740" height="414" viewBox="0 0 740 414">
 <defs><linearGradient id="sky" x1="0%" x2="0%" y1="0%" y2="100%">
  <stop stop-color="#43a3b5"/><stop offset=".44" stop-color="#ffdea1"/><stop offset=".75" stop-color="#ec884b"/>
 </linearGradient></defs>
 <path d="M0 0H740V414H0Z" fill="url(#sky)"/>
 <circle fill="#fff6b8" cx="461" cy="160" r="63"/>
 <path fill="#ffedc2" d="M1 89L119 83L144 73L172 76L204 71L222 81L339 91Z M407 147L537 140L584 131L719 142Z M249 115L326 111L374 115Z"/>
 <path fill="#c9764a" d="M0 271L39 142L71 163L95 151L117 159L151 96L171 118L197 187L233 169L240 156L273 133L308 178L329 184L357 174L390 184L425 201L478 174L513 194L576 161L615 112L676 108L740 24V369H0Z"/>
 <path fill="#ffbf63" d="M151 96L171 118L197 187L159 133L170 167Z M273 133L308 178L278 151L259 184Z M615 112L602 139L540 205L576 161Z M740 24L696 121L623 139L676 108Z"/>
 <path fill="#9a4442" d="M0 149L76 177L162 249L204 231L238 251L261 207L295 238L327 221L344 215L416 241L441 259L500 238L524 211L583 185L609 207L740 100V414H0Z"/>
 <path fill="#1b6263" d="M0 229L96 263L146 279L210 286L253 268L333 283L379 276L429 298L465 264L510 280L565 269L607 239L644 247L740 168V414H0Z"/>
 <path fill="#103c44" d="M0 246L68 294L89 286L182 315L266 299L353 331L463 312L572 307L626 268L659 275L740 224V414H0Z"/>
 <path fill="#f5cd86" d="M161 414Q190 377 346 352Q431 338 388 333Q307 320 397 307Q403 306 429 297Q413 307 387 311Q341 321 411 328Q560 341 430 369Q368 383 440 414Z"/>
</svg>
"""

static func print_texture(art:String)->Texture2D:
	var image:=Image.new()
	image.load_svg_from_string(art,2.)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func paper()->Texture2D:
	var values:=PackedByteArray()
	var rng:=RandomNumberGenerator.new()
	rng.seed=837
	values.resize(192*192)
	for i in values.size():values[i]=rng.randi_range(0,255)
	var pic:=Image.create_from_data(192,192,false,Image.FORMAT_L8,values)
	pic.generate_mipmaps()
	return ImageTexture.create_from_image(pic)

static func starlight()->String:
	var svg:=SUNSET.replace('cx="297" cy="115" r="111"','cx="317" cy="73" r="69"')
	for pair in [
		["fff0a2","fcf4d7"],["ffb846","f9e8bc"],["ee6333","8ea9bf"],["c1392c","4a6097"],
		["46968b","3d6680"],["fff5b5","89afbd"],["dc6433","415d88"],["ffbb62","899ad1"],
		["286365","2c4369"],["195157","1a3453"],["123c42","0e263f"],["679584","466783"],["ffd27a","81a3c3"]
	]:
		svg=svg.replace(pair[0],pair[1])
	return svg
