extends Node
## GameManager — Global Autoload Singleton (updated: balanced values + minigame_hint)

signal time_changed
signal day_changed
signal money_changed

## ─── PLAYER STATE ────────────────────────────────────────────────────────────
var energy: float          = 100.0
var max_energy: float      = 100.0
var debt_remaining: float  = 6000.0
var debt_paid: float       = 0.0
var total_debt: float      = 6000.0
var money: float           = 0.0
var current_day: int       = 1
var max_days: int          = 7
var current_hour: int      = 8
var current_minute: int    = 0
var sound_effect_volume: float = 0.5
var music_volume: float        = 0.5
var brightness: float          = 0.5
var game_difficulty: String    = "normal"
var debt_interest_rate: float  = 0.05

var daily_money_earned: float  = 0.0
var daily_debt_paid: float     = 0.0
var daily_energy_used: float   = 0.0
var daily_events: Array[String] = []
var jobs_done_today: int       = 0
var _today_job_ids: Array[int] = []
var _used_job_ids_today: Array[int] = []
var _prev_day_job_ids: Array[int] = []

const MINUTES_PER_REAL_SECOND: float = 2.0
var _time_accumulator: float = 0.0
var _clock_running: bool = true

## ─── FOOD ITEMS ──────────────────────────────────────────────────────────────
var food_items: Array[Dictionary] = [
	{ "name": "ข้าวเหนียวหมูปิ้ง",    "cost": 30,  "energy": 12.0, "desc": "ราคาถูก อิ่มท้อง" },
	{ "name": "เครื่องดื่มชูกำลัง",    "cost": 60,  "energy": 20.0, "desc": "พลังงานสังเคราะห์" },
	{ "name": "โปรตีนแพ็ค",           "cost": 120, "energy": 35.0, "desc": "โภชนาการสูง" },
	{ "name": "ยากระตุ้น (ตลาดมืด)", "cost": 250, "energy": 60.0, "desc": "ผิดกฎหมาย แต่ได้ผล" },
]

## ─── 50 JOBS (+ minigame_type / minigame_hint) ───────────────────────────────
var all_jobs: Array[Dictionary] = [
	## ── กลุ่มแรงงาน ──────────────────────────────────────────────────────────
	{ "id":  1, "name": "แบกของท่าเรือ",
	  "reward": 1000, "energy_cost": 40, "hours": 10,
	  "desc": "ขนตู้คอนเทนเนอร์ที่ท่าเรือ งานหนักแต่จ่ายดี",
	  "flavor": "หัวหน้างานตะโกนสั่งไม่หยุด หลังเริ่มปวดตั้งแต่ชั่วโมงที่สาม",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดตามจังหวะ — ยิ่งแม่น ยิ่งได้โบนัส",
	  "events": [
		{ "desc": "เพื่อนร่วมงานช่วยแบกส่วนหนักแทน ทำให้เสร็จเร็ว", "text_color": "green", "money_mod": 0, "energy_mod": 10 },
		{ "desc": "ของตกใส่เท้า ปวดตลอดชั่วโมงที่เหลือ", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
		{ "desc": "เจ้าของท่าพอใจงาน ให้โบนัสพิเศษ", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
	  ] },

	{ "id":  2, "name": "ส่งพัสดุด่วน",
	  "reward": 220, "energy_cost": 15, "hours": 2,
	  "desc": "ส่งกล่องปิดผนึก ไม่ต้องถามว่ามีอะไรข้างใน",
	  "flavor": "พัสดุใบที่ 7 อุ่นผิดปกติ ไม่ถาม ทิปที่ปลายทางเป็นเงินสด",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 หลบสิ่งกีดขวาง เก็บพัสดุให้ครบ",
	  "events": [
		{ "desc": "ที่อยู่ผิด ต้องย้อนทางสองรอบ", "text_color": "red", "money_mod": -20, "energy_mod": -5 },
		{ "desc": "ลูกค้าฝากทิปพิเศษ", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "เส้นทางโล่ง เสร็จก่อนเวลา", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
	  ] },

	{ "id":  3, "name": "ล้างจาน",
	  "reward": 80, "energy_cost": 8, "hours": 2,
	  "desc": "ล้างจานในร้านอาหารย่านธุรกิจ",
	  "flavor": "น้ำอุ่น กลิ่นน้ำยาล้างจาน เพลงจากวิทยุเก่า",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะให้สม่ำเสมอ อย่าให้ชาม",
	  "events": [
		{ "desc": "เจ้าของร้านเอาข้าวมาให้กิน ได้พลังงานเพิ่ม", "text_color": "green", "money_mod": 0, "energy_mod": 10 },
		{ "desc": "ทำชามแตก โดนหักค่าแรง", "text_color": "red", "money_mod": -30, "energy_mod": 0 },
	  ] },

	{ "id":  4, "name": "ยามกลางคืน",
	  "reward": 300, "energy_cost": 20, "hours": 6,
	  "desc": "เฝ้าอาคารสำนักงานตอนดึก ไม่ให้ใครเข้า",
	  "flavor": "ความเงียบในตอนตี 3 หนักกว่าที่คิด มันกดทับหัวไหล่",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองทันที อย่าให้ใครแอบเข้า",
	  "events": [
		{ "desc": "คืนสงบ ได้งีบหลับสั้นๆ ฟื้นพลังงานบ้าง", "text_color": "green", "money_mod": 0, "energy_mod": 8 },
		{ "desc": "มีคนพยายามงัดประตู ต้องตื่นตัวตลอดคืน", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id":  5, "name": "ขุดท่อระบายน้ำ",
	  "reward": 450, "energy_cost": 30, "hours": 6,
	  "desc": "งานขุดท่อใต้เมืองเก่า กลิ่นแรง แต่จ่ายดี",
	  "flavor": "ใต้ดินมืด ร้อน และมีเสียงน้ำหยด ทุกจอบที่ลงคือเงิน",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะ — จอบต้องแม่น ไม่งั้นล้า",
	  "events": [
		{ "desc": "ท่อเก่าแตก น้ำท่วมหลุม หยุดงานชั่วคราว", "text_color": "red", "money_mod": -50, "energy_mod": -10 },
		{ "desc": "ดินอ่อนกว่าที่คิด ขุดได้เร็ว", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
	  ] },

	{ "id":  6, "name": "ช่วยขนของขึ้นตึก",
	  "reward": 150, "energy_cost": 12, "hours": 2,
	  "desc": "ขนเฟอร์นิเจอร์ให้ผู้เช่าอพาร์ตเมนต์ชั้น 20",
	  "flavor": "ลิฟต์เสีย เดินบันไดทุกรอบ แต่ลูกค้าจ่ายเพิ่มสำหรับทุกชั้น",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะการก้าวขึ้นบันได — สม่ำเสมอ",
	  "events": [
		{ "desc": "ลิฟต์กลับมาใช้ได้ในรอบหลัง ประหยัดแรงมาก", "text_color": "green", "money_mod": 0, "energy_mod": 8 },
		{ "desc": "ของหนักกว่าที่บอก หลังปวดมาก", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id":  7, "name": "เก็บขยะ",
	  "reward": 120, "energy_cost": 10, "hours": 3,
	  "desc": "เก็บและคัดแยกขยะในย่านที่พักอาศัย",
	  "flavor": "คนโยนของในถุงดำ บางอย่างควรทิ้งไว้ในถุงนั้น",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 เก็บให้จังหวะ อย่าหยุดสายพาน",
	  "events": [
		{ "desc": "เจอของมีค่าถูกทิ้ง ขายได้เพิ่ม", "text_color": "green", "money_mod": 60, "energy_mod": 0 },
		{ "desc": "ถุงขยะแตก ต้องเก็บใหม่", "text_color": "red", "money_mod": 0, "energy_mod": -5 },
	  ] },

	{ "id":  8, "name": "ทาสีกำแพง",
	  "reward": 200, "energy_cost": 14, "hours": 3,
	  "desc": "ทาสีกำแพงอาคารเก่า งานตรงไปตรงมา",
	  "flavor": "กลิ่นสีผสมกับฝนที่กำลังจะมา แต่ต้องเสร็จก่อนฝนตก",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 ทาให้สม่ำเสมอ — จังหวะพู่กัน",
	  "events": [
		{ "desc": "สีถูกส่วนผสมดี ทาง่าย เสร็จเร็ว", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
		{ "desc": "ฝนตก ต้องรอแล้วทาใหม่", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id":  9, "name": "ตัดหญ้า",
	  "reward": 90, "energy_cost": 9, "hours": 2,
	  "desc": "ดูแลสวนสาธารณะขนาดเล็ก",
	  "flavor": "กลิ่นหญ้าสดผิดจากเมืองเหล็กที่เคยชิน",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะใบมีด ให้สม่ำเสมอ",
	  "events": [
		{ "desc": "หินซ่อนอยู่ในหญ้า ใบมีดเสียหาย", "text_color": "red", "money_mod": -20, "energy_mod": 0 },
		{ "desc": "ผู้ดูแลสวนชมงาน ให้โบนัส", "text_color": "green", "money_mod": 30, "energy_mod": 0 },
	  ] },

	{ "id": 10, "name": "ส่งอาหาร",
	  "reward": 180, "energy_cost": 12, "hours": 2,
	  "desc": "ส่งอาหารจากร้านสู่บ้านลูกค้า",
	  "flavor": "กล่องอาหารร้อนในมือ ที่อยู่บนหน้าจอไม่ค่อยตรง",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 ส่งให้ตรงเวลา หลบการจราจร",
	  "events": [
		{ "desc": "ลูกค้าให้ทิปเพิ่มเพราะอาหารยังร้อน", "text_color": "green", "money_mod": 50, "energy_mod": 0 },
		{ "desc": "อาหารหกระหว่างทาง ต้องจ่ายค่าเสียหาย", "text_color": "red", "money_mod": -40, "energy_mod": 0 },
	  ] },

	## ── กลุ่มบริการ ──────────────────────────────────────────────────────────
	{ "id": 11, "name": "พนักงานล้างรถ",
	  "reward": 100, "energy_cost": 8, "hours": 2,
	  "desc": "ล้างรถในอู่ขนาดเล็ก",
	  "flavor": "โฟมขาว น้ำเย็น กลิ่นยาง สลับกัน",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 ฟองสบู่ต้องสม่ำเสมอ จังหวะมือ",
	  "events": [
		{ "desc": "รถสปอร์ตราคาแพง เจ้าของจ่ายทิปหนัก", "text_color": "green", "money_mod": 60, "energy_mod": 0 },
		{ "desc": "แปรงขีดข้างรถ ถูกหักค่าแรง", "text_color": "red", "money_mod": -50, "energy_mod": 0 },
	  ] },

	{ "id": 12, "name": "ตัดผม",
	  "reward": 150, "energy_cost": 10, "hours": 2,
	  "desc": "ตัดผมให้ลูกค้าในร้านอิสระ",
	  "flavor": "กรรไกรในมือ ลูกค้าคนแรกคุยมาก ลูกค้าคนสองนิ่งผิดปกติ",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กรรไกรตามจังหวะ ให้ผมตกสม่ำเสมอ",
	  "events": [
		{ "desc": "ลูกค้าพอใจมาก บอกเพื่อนให้มาใช้บริการ โบนัส", "text_color": "green", "money_mod": 70, "energy_mod": 0 },
		{ "desc": "ตัดสั้นเกินไป ลูกค้าไม่พอใจ จ่ายน้อยลง", "text_color": "red", "money_mod": -30, "energy_mod": 0 },
	  ] },

	{ "id": 13, "name": "บริกรคาเฟ่",
	  "reward": 130, "energy_cost": 9, "hours": 2,
	  "desc": "เสิร์ฟเครื่องดื่มในคาเฟ่ใต้ดิน",
	  "flavor": "คาเฟ่นี้ขายกาแฟ แต่คนมานั่งเพื่อซื้อเวลาเงียบ",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำออร์เดอร์ลูกค้าให้แม่น ไม่ผิด",
	  "events": [
		{ "desc": "ลูกค้าประจำให้ทิปพิเศษ รู้จักชื่อ", "text_color": "green", "money_mod": 50, "energy_mod": 0 },
		{ "desc": "เทกาแฟใส่ชุดลูกค้า ต้องขอโทษและลดราคา", "text_color": "red", "money_mod": -40, "energy_mod": 0 },
	  ] },

	{ "id": 14, "name": "แคชเชียร์ตลาด",
	  "reward": 110, "energy_cost": 8, "hours": 2,
	  "desc": "คิดเงินในตลาดนัดดิจิทัล",
	  "flavor": "ลูกค้าต่อคิวยาว บางคนจ่ายด้วยคริปโต บางคนยังใช้เงินสด",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำราคาและเงินทอน อย่าผิด",
	  "events": [
		{ "desc": "วันขายดี หัวหน้าให้โบนัส", "text_color": "green", "money_mod": 40, "energy_mod": 0 },
		{ "desc": "ทอนเงินผิด ต้องชดใช้ส่วนต่าง", "text_color": "red", "money_mod": -30, "energy_mod": 0 },
	  ] },

	{ "id": 15, "name": "คนขับรถรับจ้าง",
	  "reward": 250, "energy_cost": 16, "hours": 3,
	  "desc": "ขับรถรับส่งในเมืองช่วงกลางคืน",
	  "flavor": "ผู้โดยสารแต่ละคนพาความลับมาด้วย ไม่มีใครพูดก่อน",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 เลือกเลนดี หลบโดรนตรวจการณ์",
	  "events": [
		{ "desc": "ผู้โดยสารฝากเพิ่มหลังสนทนา", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "รถติดมาก ได้น้อยกว่าที่ควร", "text_color": "red", "money_mod": -30, "energy_mod": -6 },
	  ] },

	{ "id": 16, "name": "ทำความสะอาดออฟฟิศ",
	  "reward": 140, "energy_cost": 10, "hours": 2,
	  "desc": "ทำความสะอาดออฟฟิศหลังเลิกงาน",
	  "flavor": "โต๊ะที่เรียบร้อยเกินไปบางครั้งซ่อนสิ่งที่ไม่ควรเห็น",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะไม้ถู ให้สะอาดทั่วถึง",
	  "events": [
		{ "desc": "เจอเงินตกใต้โต๊ะ", "text_color": "green", "money_mod": 40, "energy_mod": 0 },
		{ "desc": "สารเคมีทำให้หายใจลำบาก", "text_color": "red", "money_mod": 0, "energy_mod": -7 },
	  ] },

	{ "id": 17, "name": "แบกของในตลาด",
	  "reward": 95, "energy_cost": 11, "hours": 1,
	  "desc": "ช่วยพ่อค้าแม่ค้าแบกสินค้า",
	  "flavor": "ตลาดวุ่นวาย เสียงดัง กลิ่นปะปน ทุกคนเร่งรีบ",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะตลาด — เร็วและไม่หยุด",
	  "events": [
		{ "desc": "พ่อค้าแม่ค้าใจดี แบ่งอาหารให้กิน", "text_color": "green", "money_mod": 0, "energy_mod": 8 },
		{ "desc": "ของหนักกว่าที่บอก หลังเริ่มปวด", "text_color": "red", "money_mod": 0, "energy_mod": -5 },
	  ] },

	{ "id": 18, "name": "นักแสดงประกอบ",
	  "reward": 200, "energy_cost": 10, "hours": 2,
	  "desc": "นักแสดงประกอบในโฆษณา ต้องอยู่นิ่งนาน",
	  "flavor": "ยืนนิ่งสองชั่วโมงภายใต้ไฟส่องร้อนๆ แต่จ่ายดี",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำ pose และ cue จากผู้กำกับ",
	  "events": [
		{ "desc": "ผู้กำกับพอใจ ขอถ่ายเพิ่ม จ่ายโอที", "text_color": "green", "money_mod": 80, "energy_mod": -4 },
		{ "desc": "ถ่ายได้ในรอบเดียว เสร็จเร็ว", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
	  ] },

	{ "id": 19, "name": "รับส่งผู้โดยสาร",
	  "reward": 280, "energy_cost": 18, "hours": 4,
	  "desc": "ขับรถรับจ้างในย่านกลางคืน",
	  "flavor": "ผู้โดยสารแต่ละคนพาความลับมาด้วย ไม่มีใครพูดก่อน",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 เลือกเลนให้ดี โดรนตรวจการณ์อยู่ทุกที่",
	  "events": [
		{ "desc": "ผู้โดยสารฝากเพิ่มหลังสนทนา", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "รถติดมาก ได้น้อยกว่าที่ควร", "text_color": "red", "money_mod": -30, "energy_mod": -6 },
		{ "desc": "ผู้โดยสารแนะนำงานพิเศษในอนาคต", "text_color": "white", "money_mod": 60, "energy_mod": 0 },
	  ] },

	{ "id": 20, "name": "ดูแลเด็กชั่วคราว",
	  "reward": 150, "energy_cost": 8, "hours": 2,
	  "desc": "ดูแลเด็กให้ผู้ปกครองที่ไม่มีเวลา",
	  "flavor": "เด็กถามคำถามที่ตอบยากที่สุดในชีวิต 'ทำไมคนถึงต้องทำงานตลอด'",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำตำแหน่งการ์ดให้แม่น — เด็กดูอยู่นะ",
	  "events": [
		{ "desc": "เด็กหลับเร็ว งานง่าย มีเวลาพักด้วย", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
		{ "desc": "เด็กซุกซน วิ่งหนี ต้องตามหาเกือบครึ่งชั่วโมง", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	## ── กลุ่มเทคโนโลยี ───────────────────────────────────────────────────────
	{ "id": 21, "name": "ซ่อมคอมพิวเตอร์",
	  "reward": 250, "energy_cost": 12, "hours": 2,
	  "desc": "ซ่อมเครื่องคอมพิวเตอร์ในบ้าน",
	  "flavor": "ไฟล์ที่ลูกค้าลืมลบบอกเรื่องราวมากกว่าที่ควรรู้ ทำเป็นไม่เห็น",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อสายให้ถูกสี — ระบบรอออนไลน์",
	  "events": [
		{ "desc": "ปัญหาง่ายกว่าที่คิด เสร็จเร็ว ลูกค้าจ่ายเต็ม", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
		{ "desc": "เครื่องพังหนักกว่าคาด ต้องใช้เวลาและทักษะมากขึ้น", "text_color": "red", "money_mod": -30, "energy_mod": -5 },
	  ] },

	{ "id": 22, "name": "ติดตั้งกล้องวงจรปิด",
	  "reward": 320, "energy_cost": 15, "hours": 3,
	  "desc": "ติดตั้งระบบกล้องในอาคารพาณิชย์",
	  "flavor": "กล้องทุกตัวที่ติดตั้งบันทึกทุกอย่าง รวมถึงตัวเองด้วย",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 กล้องต้องออนไลน์ก่อนรุ่งเช้า ต่อสายให้ถูก",
	  "events": [
		{ "desc": "ระบบทดสอบผ่านทันที ลูกค้าพอใจ", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "สายสั้นเกิน ต้องซื้อเพิ่ม หักจากค่าแรง", "text_color": "red", "money_mod": -50, "energy_mod": -5 },
	  ] },

	{ "id": 23, "name": "ซ่อมโดรน",
	  "reward": 380, "energy_cost": 18, "hours": 3,
	  "desc": "ซ่อมโดรนส่งของให้บริษัทโลจิสติกส์",
	  "flavor": "ปีกซ้ายหักแบบแปลก เหมือนโดนยิงมากกว่าจะตก",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อวงจรให้ถูก โดรนต้องบินได้",
	  "events": [
		{ "desc": "โดรนบินได้สมบูรณ์แบบ ลูกค้าสั่งซ่อมเพิ่ม", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "อุปกรณ์ไม่มีอะไหล่ ต้องดัดแปลง ใช้เวลานาน", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 24, "name": "เขียนโค้ดอิสระ",
	  "reward": 500, "energy_cost": 22, "hours": 4,
	  "desc": "รับงาน freelance เขียนโปรแกรมเล็กน้อย",
	  "flavor": "Deadline คืนนี้ กาแฟหมดแล้ว ยังเหลือ bug อีก 3 ตัว",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 เชื่อม logic ให้ถูก — ไม่มี runtime error",
	  "events": [
		{ "desc": "ลูกค้าขอ feature เพิ่ม แต่จ่ายเพิ่มด้วย", "text_color": "green", "money_mod": 150, "energy_mod": -5 },
		{ "desc": "ลูกค้าเปลี่ยน spec กลางทาง ต้องเริ่มใหม่ครึ่งหนึ่ง", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 25, "name": "แฮกข้อมูลรับจ้าง",
	  "reward": 700, "energy_cost": 25, "hours": 3,
	  "desc": "เจาะระบบข้อมูลตามคำขอลูกค้า",
	  "flavor": "ระบบป้องกันดีกว่าที่บอก นิ้วพิมพ์เร็วขึ้น หัวใจก็เต้นเร็วขึ้น",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อ path ให้ถูก ก่อน firewall ตรวจเจอ",
	  "events": [
		{ "desc": "เข้าถึงข้อมูลได้เร็วกว่าที่คาด โบนัส", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "ระบบตรวจจับ ต้องออกก่อน ได้แค่ครึ่ง", "text_color": "red", "money_mod": -200, "energy_mod": -10 },
	  ] },

	## ── กลุ่มลอบเร้น ─────────────────────────────────────────────────────────
	{ "id": 26, "name": "ลักลอบขนสินค้า",
	  "reward": 600, "energy_cost": 22, "hours": 3,
	  "desc": "ขนของต้องห้ามผ่านด่านตรวจ",
	  "flavor": "กล่องเล็กที่แลกด้วยความเสี่ยงสูง เส้นทางนี้คนเดินน้อย",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 เคลื่อนไหวตอน safe zone เท่านั้น",
	  "events": [
		{ "desc": "เส้นทางถูกปิด ต้องอ้อมไกล", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
		{ "desc": "ผ่านไปได้อย่างราบรื่น โบนัส", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
	  ] },

	{ "id": 27, "name": "ทำงานให้เจ้าหนี้",
	  "reward": 650, "energy_cost": 24, "hours": 3,
	  "desc": "รับงานจากเจ้าหนี้เพื่อลดหนี้บางส่วน",
	  "flavor": "ทำงานให้คนที่เธอเป็นหนี้ มันรู้สึกแปลกๆ แต่ยังดีกว่าไม่ได้เงิน",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองทันทีเมื่อสัญญาณมา",
	  "events": [
		{ "desc": "เจ้าหนี้พอใจ ลดหนี้ให้พิเศษนอกเหนือจากค่าจ้าง", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "เจ้าหนี้เพิ่มงานกลางคัน ต้องทำมากกว่าที่ตกลง", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 28, "name": "สอดแนมให้จ้าง",
	  "reward": 800, "energy_cost": 22, "hours": 4,
	  "desc": "ติดตามและรายงานการเคลื่อนไหวของเป้าหมาย",
	  "flavor": "เป้าหมายกินข้าวคนเดียวทุกวัน มองออกไปนอกหน้าต่างบ่อยๆ",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ซ่อนตัวในเงา กดตอน safe zone",
	  "events": [
		{ "desc": "เป้าหมายเปลี่ยนเส้นทางกะทันหัน ต้องวิ่งตาม", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
		{ "desc": "ได้ข้อมูลสำคัญ โบนัสพิเศษ", "text_color": "green", "money_mod": 250, "energy_mod": 0 },
		{ "desc": "เป้าหมายไม่ทำอะไรน่าสนใจ รายงานเปล่า", "text_color": "white", "money_mod": 0, "energy_mod": 0 },
	  ] },

	{ "id": 29, "name": "ขนยาเถื่อน",
	  "reward": 1100, "energy_cost": 35, "hours": 3,
	  "desc": "ขนสินค้าต้องห้ามผ่านย่านที่ควบคุม",
	  "flavor": "กล่องเล็กที่แลกด้วยความเสี่ยงสูง เส้นทางนี้คนเดินน้อย",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ผ่านด่านให้ราบรื่น อย่าให้มีร่องรอย",
	  "events": [
		{ "desc": "เส้นทางถูกปิด ต้องอ้อมไกล เหนื่อยมาก", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
		{ "desc": "ผ่านไปได้อย่างราบรื่น โบนัส", "text_color": "green", "money_mod": 300, "energy_mod": 0 },
	  ] },

	{ "id": 30, "name": "ยามคุมฝูงชน",
	  "reward": 420, "energy_cost": 25, "hours": 4,
	  "desc": "ดูแลความปลอดภัยในงานใต้ดิน",
	  "flavor": "ฝูงชนเมาและตื่นเต้น ทุกคนดูเหมือนรอเหตุการณ์บางอย่างจะเกิด",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ หยุดการวุ่นวายก่อนบานปลาย",
	  "events": [
		{ "desc": "เกิดทะเลาะวิวาทเล็กน้อย หยุดได้ก่อน ได้รับคำชม", "text_color": "green", "money_mod": 80, "energy_mod": -8 },
		{ "desc": "ทะเลาะวิวาทใหญ่ ต้องใช้แรงมาก", "text_color": "red", "money_mod": 50, "energy_mod": -15 },
		{ "desc": "คืนสงบ ได้นั่งดูการแสดงฟรีด้วย", "text_color": "white", "money_mod": 0, "energy_mod": 0 },
	  ] },

	## ── กลุ่มทักษะพิเศษ ──────────────────────────────────────────────────────
	{ "id": 31, "name": "สอนพิเศษ",
	  "reward": 300, "energy_cost": 12, "hours": 2,
	  "desc": "สอนพิเศษให้เด็กในย่าน",
	  "flavor": "เด็กเรียนรู้เร็วกว่าที่คิด บางทีการสอนผู้อื่นทำให้เราเรียนรู้ตัวเองด้วย",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จับคู่ได้ครบก่อนเวลาหมด",
	  "events": [
		{ "desc": "เด็กเข้าใจบทเรียนเร็ว เสร็จก่อนเวลา", "text_color": "green", "money_mod": 0, "energy_mod": 5 },
		{ "desc": "เด็กไม่ตั้งใจ ต้องอธิบายซ้ำหลายรอบ", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 32, "name": "แปลภาษา",
	  "reward": 280, "energy_cost": 11, "hours": 2,
	  "desc": "แปลเอกสารด่วนให้บริษัท",
	  "flavor": "บางประโยคในเอกสารมีความหมายสองนัย ใช้อันไหนดี",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำคำศัพท์และจับคู่ความหมาย",
	  "events": [
		{ "desc": "ลูกค้าพอใจคุณภาพ จ้างงานต่อ", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "แปลคำสำคัญผิด ต้องแก้ไข เสียเวลา", "text_color": "red", "money_mod": -50, "energy_mod": -5 },
	  ] },

	{ "id": 33, "name": "ถ่ายรูปรับจ้าง",
	  "reward": 350, "energy_cost": 14, "hours": 3,
	  "desc": "ถ่ายรูปงานแต่งงานเล็กๆ",
	  "flavor": "คู่บ่าวสาวในชุดไซเบอร์พังค์ ฉากหลังเป็นท้องฟ้านีออน",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำท่าทางและจัดองค์ประกอบให้ถูก",
	  "events": [
		{ "desc": "รูปออกมาสวยมาก ลูกค้าให้ทิปหนัก", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "แบตกล้องหมด ต้องขอยืมมือถือลูกค้า", "text_color": "red", "money_mod": -50, "energy_mod": -5 },
	  ] },

	{ "id": 34, "name": "ออกแบบโปสเตอร์",
	  "reward": 400, "energy_cost": 16, "hours": 3,
	  "desc": "ออกแบบโปสเตอร์งานอีเวนต์ใต้ดิน",
	  "flavor": "ลูกค้าบอกแค่ว่า 'ให้มันดูอันตราย' ส่วนที่เหลือแล้วแต่เรา",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำ design brief และจัดวาง element",
	  "events": [
		{ "desc": "ลูกค้าชอบมาก ขอสั่งทำอีกชุด", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "ลูกค้าเปลี่ยนใจหลายครั้ง", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 35, "name": "นักดนตรีข้างถนน",
	  "reward": 160, "energy_cost": 10, "hours": 2,
	  "desc": "เล่นดนตรีบนถนนสายนีออน",
	  "flavor": "บางคนหยุดฟัง บางคนเดินผ่าน แต่เงินในหมวกค่อยๆ เพิ่ม",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดตามจังหวะโน้ต ให้เพลงไหลลื่น",
	  "events": [
		{ "desc": "นักธุรกิจผ่านมาใส่เงินก้อนใหญ่", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "ฝนตก คนหายไปหมด", "text_color": "red", "money_mod": -30, "energy_mod": -5 },
	  ] },

	{ "id": 36, "name": "ทดสอบเกม VR",
	  "reward": 340, "energy_cost": 13, "hours": 3,
	  "desc": "ทดสอบเกม VR ใหม่ก่อนวางขาย",
	  "flavor": "กราฟิกสวย แต่มีบั๊กที่ทำให้รู้สึกคลื่นไส้ในรอบที่สาม",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองต่อ event ในเกม VR",
	  "events": [
		{ "desc": "เจอบั๊กสำคัญ ทีมให้โบนัส Bug Bounty", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "VR ทำให้คลื่นไส้ ต้องหยุดพักบ่อย", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 37, "name": "เทรนเนอร์ส่วนตัว",
	  "reward": 320, "energy_cost": 15, "hours": 2,
	  "desc": "ฝึกออกกำลังกายให้ลูกค้า",
	  "flavor": "ลูกค้าบอกว่าต้องการลดน้ำหนัก แต่มาสายและขอน้ำดื่มตลอด",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะการออกกำลังกาย ให้ครบ rep",
	  "events": [
		{ "desc": "ลูกค้าพัฒนาเห็นชัด นัดซ้อมเพิ่มและจ่ายเพิ่ม", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "ลูกค้าหมดแรงกลางคัน ต้องดูแลพิเศษ", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 38, "name": "ล่ามในการประชุม",
	  "reward": 450, "energy_cost": 18, "hours": 3,
	  "desc": "แปลภาษาสดในการประชุมลับ",
	  "flavor": "ทุกคำที่แปลมีผลต่อดีลมูลค่าหลายล้าน ต้องแม่นยำ",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำและจับคู่คำพูดได้แม่นยำ",
	  "events": [
		{ "desc": "แปลได้ราบรื่น ดีลสำเร็จ ได้รับโบนัส", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "ผิดพลาดในคำศัพท์เฉพาะ ลูกค้าต้องแก้ไขกันเอง", "text_color": "red", "money_mod": -80, "energy_mod": -8 },
	  ] },

	{ "id": 39, "name": "เจ้าหน้าที่รักษาความปลอดภัย VIP",
	  "reward": 550, "energy_cost": 22, "hours": 4,
	  "desc": "คุ้มครอง VIP ในงานสำคัญ",
	  "flavor": "VIP นิ่งแต่ตาแลหน้าตลอด เหมือนรู้ว่ามีบางอย่างผิดปกติ",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองทันทีต่อภัยคุกคาม",
	  "events": [
		{ "desc": "ตรวจพบผู้ต้องสงสัยก่อน รับโบนัส", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "VIP เดินออกจากเส้นทางป้องกัน ต้องตามจนเหนื่อย", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 40, "name": "ดูแลเครื่องจักรในโรงงาน",
	  "reward": 380, "energy_cost": 20, "hours": 4,
	  "desc": "เฝ้าดูแลสายพานการผลิตในโรงงาน",
	  "flavor": "เสียงเครื่องจักรดังตลอด 4 ชั่วโมง หูอื้อตอนออกมา",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ กดหยุดเครื่องทันทีเมื่อมีปัญหา",
	  "events": [
		{ "desc": "สายพานขัดข้อง ตรวจเจอและแก้ได้ทัน รับโบนัส", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "เครื่องร้อนจัด ต้องหยุดพักระบายความร้อน", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	## ── กลุ่มพิเศษ/อันตราย ───────────────────────────────────────────────────
	{ "id": 41, "name": "นักสู้รับจ้าง",
	  "reward": 900, "energy_cost": 45, "hours": 2,
	  "desc": "ชกมวยในสนามใต้ดินเพื่อเงิน",
	  "flavor": "กฎเดียวในสนามนี้คือไม่มีกฎ และคนดูต้องการเลือด",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ หลบและโต้กลับทันทีที่เห็นช่อง",
	  "events": [
		{ "desc": "คู่ต่อสู้อ่อนกว่าที่คิด ชนะเร็ว ได้โบนัส", "text_color": "green", "money_mod": 300, "energy_mod": 0 },
		{ "desc": "โดนหมัดกลางหน้า เจ็บมาก แต่ยังชนะได้", "text_color": "red", "money_mod": 0, "energy_mod": -20 },
	  ] },

	{ "id": 42, "name": "รับจ้างไล่หนี้",
	  "reward": 750, "energy_cost": 30, "hours": 3,
	  "desc": "ไปเก็บหนี้แทนเจ้าหนี้คนอื่น",
	  "flavor": "เหมือนส่องกระจก เพียงแต่ฝั่งนี้ถือเก้าอี้",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ข่มขู่ในจังหวะที่ถูกต้อง ไม่ก้าวร้าว",
	  "events": [
		{ "desc": "ลูกหนี้จ่ายทันที ได้ส่วนแบ่งเพิ่ม", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "ลูกหนี้หนีหน้าต่าง ต้องรายงานว่าไม่เจอ ได้แค่ครึ่ง", "text_color": "red", "money_mod": -200, "energy_mod": -8 },
	  ] },

	{ "id": 43, "name": "ทำลายหลักฐาน",
	  "reward": 1200, "energy_cost": 35, "hours": 2,
	  "desc": "ลบข้อมูลและเผาเอกสารตามคำสั่ง",
	  "flavor": "ไม่ถามว่าเพราะอะไร ไม่บอกชื่อใคร แค่ทำให้หายไป",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ทำในเวลาที่กล้องหันไปทางอื่น",
	  "events": [
		{ "desc": "ทำสำเร็จโดยไม่มีร่องรอย จ่ายเต็มทันที", "text_color": "green", "money_mod": 0, "energy_mod": 0 },
		{ "desc": "ระบบสำรองข้อมูลอัตโนมัติ ต้องใช้เวลาเพิ่ม", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 44, "name": "คนกลางดีลอาวุธ",
	  "reward": 1500, "energy_cost": 40, "hours": 3,
	  "desc": "อำนวยความสะดวกในการซื้อขายอาวุธผิดกฎหมาย",
	  "flavor": "ทั้งสองฝ่ายไม่ไว้ใจกัน ต้องการคนกลางที่ไม่มีอะไรจะเสีย",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 รักษาสมดุล ไม่ให้ฝ่ายไหนกดปุ่มก่อน",
	  "events": [
		{ "desc": "ดีลสำเร็จ ได้ค่าคอมมิชชั่นสูง", "text_color": "green", "money_mod": 400, "energy_mod": 0 },
		{ "desc": "ฝ่ายหนึ่งผิดสัญญา เกือบเกิดเหตุ ต้องหนีออกมา", "text_color": "red", "money_mod": -300, "energy_mod": -20 },
	  ] },

	{ "id": 45, "name": "ล่าหัว",
	  "reward": 2000, "energy_cost": 50, "hours": 8,
	  "desc": "ตามหาเป้าหมายที่มีหัวค่าง",
	  "flavor": "ภาพถ่ายเก่าในกระเป๋า ใบหน้าพร่ามัว แต่ยังจำได้ว่าเคยเจอ",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ติดตามอย่างเงียบ จับจังหวะที่ถูกต้อง",
	  "events": [
		{ "desc": "เป้าหมายพลาดท่า จับได้โดยไม่เกิดเหตุ", "text_color": "green", "money_mod": 500, "energy_mod": 0 },
		{ "desc": "เป้าหมายรู้ตัว ต้องไล่ตาม เหนื่อยมาก", "text_color": "red", "money_mod": 0, "energy_mod": -25 },
	  ] },

	## ── กลุ่มอื่นๆ ───────────────────────────────────────────────────────────
	{ "id": 46, "name": "พยาบาลฉุกเฉิน",
	  "reward": 600, "energy_cost": 25, "hours": 4,
	  "desc": "ช่วยเหลือผู้บาดเจ็บในย่านชนบทดิจิทัล",
	  "flavor": "คนไข้ไม่มีบัตรประกัน แต่ยังหายใจ นั่นพอแล้ว",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองต่ออาการฉุกเฉินทันที",
	  "events": [
		{ "desc": "ผู้ป่วยฟื้น ครอบครัวให้เงินเพิ่ม", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "อาการหนักกว่าที่คิด ต้องทำงานหนักกว่าปกติ", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 47, "name": "ไกด์นำทาง",
	  "reward": 220, "energy_cost": 13, "hours": 3,
	  "desc": "พาชาวต่างชาติเที่ยวในย่านเมืองเก่า",
	  "flavor": "นักท่องเที่ยวถามว่าตึกไหนคือโรงแรม ทั้งที่ทุกตึกมีป้าย HOTEL สีนีออน",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำเส้นทางและจุดสำคัญให้แม่น",
	  "events": [
		{ "desc": "นักท่องเที่ยวพอใจมาก ให้ทิปหนัก", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "นำทางผิด ต้องย้อนกลับ เสียเวลา", "text_color": "red", "money_mod": -30, "energy_mod": -8 },
	  ] },

	{ "id": 48, "name": "ช่างภาพใต้น้ำ",
	  "reward": 500, "energy_cost": 20, "hours": 3,
	  "desc": "ถ่ายภาพใต้น้ำในอ่างเก็บน้ำเมือง",
	  "flavor": "น้ำใต้เมืองสีเขียว มีสิ่งที่ไม่ควรอยู่ที่นั่น แต่กล้องก็จับมันได้",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำ frame composition ก่อนกดชัตเตอร์",
	  "events": [
		{ "desc": "ภาพที่ได้ผิดปกติสวย ขายต่อได้ราคาสูง", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "กล้องรั่ว ต้องขึ้นเร็ว ถ่ายได้ไม่ครบ", "text_color": "red", "money_mod": -100, "energy_mod": -8 },
	  ] },

	{ "id": 49, "name": "ผู้ทดสอบอาหาร",
	  "reward": 180, "energy_cost": 6, "hours": 2,
	  "desc": "ทดสอบเมนูใหม่ในร้านอาหารทดลอง",
	  "flavor": "รสชาติที่ 7 อธิบายไม่ได้ แต่กินแล้วรู้สึกเหมือนเคยกินมาก่อนในฝัน",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำรสชาติและ feedback ให้ถูกต้อง",
	  "events": [
		{ "desc": "เมนูพิเศษคืนนี้ได้พลังงานเพิ่ม", "text_color": "green", "money_mod": 0, "energy_mod": 15 },
		{ "desc": "เมนูทดลองออกฤทธิ์แปลก ท้องไส้ปั่นป่วน", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 50, "name": "ขนของอวกาศ",
	  "reward": 2500, "energy_cost": 60, "hours": 12,
	  "desc": "ขนสินค้าผ่านระบบขนส่งระหว่างดาวเทียม",
	  "flavor": "งานนี้ไม่มีบนกระดาษ ไม่มีชื่อ ไม่มีใบเสร็จ แต่เงินเข้าทันที",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะในอวกาศ — แรงโน้มถ่วงเป็นศูนย์ ต้องสม่ำเสมอ",
	  "events": [
		{ "desc": "ระบบนำทางอัตโนมัติช่วย ประหยัดแรง", "text_color": "green", "money_mod": 0, "energy_mod": 15 },
		{ "desc": "สัญญาณรบกวน ต้องทำงานด้วยตนเอง เหนื่อยมาก", "text_color": "red", "money_mod": 0, "energy_mod": -20 },
	  ] },
]

## ─── CLOCK ───────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	if not _clock_running:
		return
	_time_accumulator += delta
	var minutes_to_add: int = int(_time_accumulator * MINUTES_PER_REAL_SECOND)
	if minutes_to_add <= 0:
		return
	_time_accumulator -= float(minutes_to_add) / MINUTES_PER_REAL_SECOND
	current_minute += minutes_to_add
	@warning_ignore("integer_division")
	var hour_carry: int = current_minute / 60
	current_minute = current_minute % 60
	if hour_carry > 0:
		current_hour += hour_carry
		if current_hour >= 24:
			current_hour = current_hour % 24
			_midnight_day_advance()
	time_changed.emit()

func _midnight_day_advance() -> void:
	debt_remaining *= (1.0 + debt_interest_rate)
	current_day += 1
	_prev_day_job_ids = _today_job_ids.duplicate()
	_used_job_ids_today.clear()
	jobs_done_today = 0
	daily_money_earned = 0.0; daily_debt_paid = 0.0; daily_energy_used = 0.0
	daily_events.clear()
	_generate_day_jobs()
	day_changed.emit()

func pause_clock() -> void:  _clock_running = false
func resume_clock() -> void: _clock_running = true

## ─── DIFFICULTY ──────────────────────────────────────────────────────────────
func _apply_difficulty() -> void:
	match game_difficulty:
		"easy":
			debt_interest_rate = 0.02; max_days = 9; max_energy = 120.0
			energy = 120.0; total_debt = 3000.0; debt_remaining = 3000.0
		"normal":
			debt_interest_rate = 0.05; max_days = 7; max_energy = 100.0
			energy = 100.0; total_debt = 6000.0; debt_remaining = 6000.0
		"hard":
			debt_interest_rate = 0.09; max_days = 5; max_energy = 80.0
			energy = 80.0; total_debt = 10000.0; debt_remaining = 10000.0

## ─── JOB POOL ────────────────────────────────────────────────────────────────
func _generate_day_jobs() -> void:
	var pool: Array[int] = []
	for j in all_jobs:
		pool.append(j["id"])
	for used in _used_job_ids_today:
		pool.erase(used)
	var carryovers: Array[int] = []
	for pid in _prev_day_job_ids:
		if pid in pool and carryovers.size() < 2:
			carryovers.append(pid)
			pool.erase(pid)
	pool.shuffle()
	var new_jobs: Array[int] = []
	new_jobs.append_array(carryovers)
	for i in range(mini(3 - new_jobs.size(), pool.size())):
		new_jobs.append(pool[i])
	_today_job_ids = new_jobs

func refresh_jobs_after_pick(picked_id: int) -> void:
	_used_job_ids_today.append(picked_id)
	_today_job_ids.erase(picked_id)
	var used_all: Array[int] = _used_job_ids_today.duplicate()
	used_all.append_array(_today_job_ids)
	var candidates: Array[int] = []
	for j in all_jobs:
		if not (j["id"] in used_all):
			candidates.append(j["id"])
	candidates.shuffle()
	if candidates.size() > 0:
		_today_job_ids.append(candidates[0])

func get_today_jobs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for jid in _today_job_ids:
		for j in all_jobs:
			if j["id"] == jid:
				result.append(j)
				break
	return result

## ─── TIME ────────────────────────────────────────────────────────────────────
func advance_time(hours: int) -> void:
	current_hour = (current_hour + hours) % 24
	time_changed.emit()

func get_time_string() -> String:
	var period := "AM" if current_hour < 12 else "PM"
	var h := current_hour % 12
	if h == 0: h = 12
	return "%d:%02d %s" % [h, current_minute, period]

func get_day_string() -> String:
	return "วันที่ %d / %d" % [current_day, max_days]

## ─── GETTERS ─────────────────────────────────────────────────────────────────
func get_energy_percent() -> float:
	return clampf((energy / max_energy) * 100.0, 0.0, 100.0)

func get_debt_percent() -> float:
	if total_debt <= 0.0: return 0.0
	return clampf((debt_remaining / total_debt) * 100.0, 0.0, 100.0)

func get_paid_percent() -> float:
	if total_debt <= 0.0: return 100.0
	return clampf((debt_paid / total_debt) * 100.0, 0.0, 100.0)

## ─── ACTIONS ─────────────────────────────────────────────────────────────────
func do_job(job: Dictionary) -> Dictionary:
	var money_earned: float = float(job["reward"])
	var energy_used: float  = float(job["energy_cost"])
	var event_desc: String  = ""
	var event_color: String = "white"
	var had_event := false

	if randf() < 0.45:
		var job_events: Array = job.get("events", [])
		if job_events.size() > 0:
			var ev: Dictionary = job_events[randi() % job_events.size()]
			money_earned += float(ev.get("money_mod", 0))
			energy_used  -= float(ev.get("energy_mod", 0))
			energy_used   = maxf(energy_used, 0.0)
			event_desc    = ev.get("desc", "")
			event_color   = ev.get("text_color", "white")
			had_event     = true

	money_earned = maxf(money_earned, 0.0)
	money        += money_earned
	energy       -= energy_used
	energy        = maxf(energy, 0.0)
	advance_time(job["hours"])
	jobs_done_today += 1
	daily_money_earned += money_earned
	daily_energy_used  += energy_used
	if had_event:
		daily_events.append(event_desc)
	refresh_jobs_after_pick(job["id"])
	money_changed.emit()

	return {
		"job":              job,
		"money_earned":     money_earned,
		"energy_used":      energy_used,
		"event_desc":       event_desc,
		"event_color":      event_color,
		"had_event":        had_event,
		"energy_remaining": energy,
	}

func pay_debt_partial(amount: float) -> void:
	amount = minf(amount, debt_remaining)
	amount = minf(amount, money)
	if amount <= 0.0: return
	money -= amount; debt_remaining -= amount
	debt_remaining = maxf(debt_remaining, 0.0)
	debt_paid += amount; daily_debt_paid += amount
	energy -= max_energy * 0.05; energy = maxf(energy, 0.0)
	money_changed.emit()

func pay_debt(amount: float) -> void:
	pay_debt_partial(amount)

func buy_food(item_index: int) -> bool:
	if item_index < 0 or item_index >= food_items.size(): return false
	var item: Dictionary = food_items[item_index]
	if money < float(item["cost"]): return false
	money  -= float(item["cost"])
	energy  = minf(energy + item["energy"], max_energy)
	money_changed.emit()
	return true

func save_money() -> void:
	energy = minf(energy + max_energy * 0.05, max_energy)

func rest() -> Dictionary:
	var recovery := randf_range(0.42, 0.52) * max_energy
	energy = minf(energy + recovery, max_energy)
	var summary_lines := build_day_summary_lines()
	debt_remaining *= (1.0 + debt_interest_rate)
	var old_day := current_day
	current_day += 1; current_hour = 8; current_minute = 0; _time_accumulator = 0.0
	_prev_day_job_ids = _today_job_ids.duplicate()
	_used_job_ids_today.clear(); jobs_done_today = 0
	daily_money_earned = 0.0; daily_debt_paid = 0.0; daily_energy_used = 0.0
	daily_events.clear(); _generate_day_jobs(); day_changed.emit()
	return { "day": old_day, "summary_lines": summary_lines, "energy_recovered": recovery }

func build_day_summary_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	lines.append({ "text": "วันที่ %d  —  สิ้นสุดกะทำงาน" % current_day, "color": "header" })
	lines.append({ "text": "", "color": "spacer" })
	lines.append({ "text": "งานที่ทำวันนี้:      %d งาน" % jobs_done_today, "color": "normal" })
	lines.append({ "text": "รายได้วันนี้:        $%.0f" % daily_money_earned, "color": "green" })
	if daily_debt_paid > 0.0:
		lines.append({ "text": "จ่ายหนี้วันนี้:      $%.0f" % daily_debt_paid, "color": "green" })
	lines.append({ "text": "พลังงานที่ใช้ไป:     %.0f%%" % daily_energy_used, "color": "yellow" })
	lines.append({ "text": "", "color": "spacer" })
	if daily_events.size() > 0:
		lines.append({ "text": "เหตุการณ์วันนี้:", "color": "dim" })
		for ev in daily_events:
			lines.append({ "text": "  " + ev, "color": "dim" })
		lines.append({ "text": "", "color": "spacer" })
	var next_debt := debt_remaining * (1.0 + debt_interest_rate)
	lines.append({ "text": "หนี้คงเหลือ:         $%.0f" % debt_remaining, "color": "red" })
	lines.append({ "text": "หลังดอกเบี้ย:        $%.0f  (+%.0f%% / วัน)" % [next_debt, debt_interest_rate * 100.0], "color": "red" })
	lines.append({ "text": "พลังงานพรุ่งนี้:     %.0f%%" % energy, "color": "yellow" })
	return lines

func check_condition() -> String:
	if debt_remaining <= 0.0: return "win"
	if energy <= 0.0: return "lose_energy"
	if current_day > max_days: return "lose_time"
	return "continue"

func reset_game() -> void:
	debt_paid = 0.0; money = 0.0; current_day = 1; current_hour = 8; current_minute = 0
	daily_money_earned = 0.0; daily_debt_paid = 0.0; daily_energy_used = 0.0
	daily_events.clear(); jobs_done_today = 0
	_today_job_ids.clear(); _used_job_ids_today.clear(); _prev_day_job_ids.clear()
	_clock_running = true; _time_accumulator = 0.0
	_apply_difficulty(); _generate_day_jobs()
