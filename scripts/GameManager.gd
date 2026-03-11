extends Node
## GameManager — Global Autoload Singleton
## FIXES:
##   - เพิ่ม _minigame_types_done_today tracking (จำกัด 6 งาน/วัน by type)
##   - ปรับ economy: normal 5%→3%, hard 9%→5% (winnable with good minigame play)
##   - เพิ่ม is_daily_limit_reached() + get_remaining_types_today()
##   - refresh_jobs_after_pick() เลือก job ที่ยังไม่ได้เล่น type วันนี้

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
var debt_interest_rate: float  = 0.03

var daily_money_earned: float  = 0.0
var daily_debt_paid: float     = 0.0
var daily_energy_used: float   = 0.0
var daily_events: Array[String] = []
var jobs_done_today: int       = 0
var _today_job_ids: Array[int] = []
var _used_job_ids_today: Array[int] = []
var _prev_day_job_ids: Array[int] = []
## NEW: ติดตาม minigame type ที่เล่นไปแล้ววันนี้
var _minigame_types_done_today: Array[String] = []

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
	  "flavor": "GPS นำไปส่งซอยที่ไม่มีบนแผนที่ แต่ที่อยู่ถูกต้อง",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 หลบสิ่งกีดขวาง — ยิ่งส่งเร็ว ยิ่งได้โบนัส",
	  "events": [
		{ "desc": "ผู้รับพัสดุให้ทิปเป็นเหรียญ crypto เก่า", "text_color": "green", "money_mod": 50, "energy_mod": 0 },
		{ "desc": "โดนรถจักรยานยนต์ชนเบาๆ พัสดุรอด แต่ขาเจ็บ", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id":  3, "name": "ล้างจาน",
	  "reward": 150, "energy_cost": 12, "hours": 3,
	  "desc": "ล้างจานในร้านอาหารสุดยุ่ง",
	  "flavor": "ไอน้ำร้อน จานล้นซิงค์ หัวหน้าครัวตะโกนให้เร็วขึ้น",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะล้างจาน — อย่าให้จานล้น",
	  "events": [
		{ "desc": "ร้านยุ่งเป็นพิเศษ ได้ค่าล่วงเวลา", "text_color": "green", "money_mod": 50, "energy_mod": 0 },
		{ "desc": "จานแตก หักออกจากค่าแรง", "text_color": "red", "money_mod": -30, "energy_mod": -5 },
	  ] },

	{ "id":  4, "name": "ส่งอาหาร",
	  "reward": 180, "energy_cost": 10, "hours": 2,
	  "desc": "รับ-ส่งอาหารในย่านธุรกิจ",
	  "flavor": "ลูกค้าคนแรกไม่รับโทรศัพท์ คนที่สองอยู่ชั้น 40 ลิฟต์เสีย",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 ส่งอาหารให้ทันเวลา — หลบรถและคนเดินถนน",
	  "events": [
		{ "desc": "ลูกค้าประทับใจ ให้ทิปเพิ่ม", "text_color": "green", "money_mod": 60, "energy_mod": 0 },
		{ "desc": "อาหารหกบางส่วน ต้องขอโทษและลดราคา", "text_color": "red", "money_mod": -40, "energy_mod": -5 },
	  ] },

	{ "id":  5, "name": "บริกรคาเฟ่",
	  "reward": 200, "energy_cost": 13, "hours": 3,
	  "desc": "เสิร์ฟกาแฟในร้านสไตล์นีออน",
	  "flavor": "ลูกค้าสั่งเมนูที่ไม่มีในเมนู แต่บาริสต้าทำให้ได้",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำออเดอร์ลูกค้า — จับคู่ให้ถูก",
	  "events": [
		{ "desc": "กลุ่มออฟฟิศให้ทิปรวมหนัก", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "ทะเลาะกับลูกค้าขี้บ่น เจ้าของร้านหักค่าแรง", "text_color": "red", "money_mod": -50, "energy_mod": -5 },
	  ] },

	{ "id":  6, "name": "ยามกลางคืน",
	  "reward": 300, "energy_cost": 18, "hours": 6,
	  "desc": "เฝ้าอาคารสำนักงานตลอดคืน",
	  "flavor": "ตี 3 ได้ยินเสียงบนชั้น 7 แต่ลิฟต์ไม่ทำงาน",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ กดทันทีเมื่อมีสัญญาณแจ้งเตือน",
	  "events": [
		{ "desc": "จับโจรได้ หัวหน้าชื่นชม ได้โบนัส", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "หลับระหว่างเวร โดนเจ้าของอาคารหัก", "text_color": "red", "money_mod": -80, "energy_mod": -10 },
	  ] },

	{ "id":  7, "name": "ขุดท่อ",
	  "reward": 280, "energy_cost": 22, "hours": 4,
	  "desc": "ขุดท่อระบายน้ำใต้ถนน",
	  "flavor": "ดินข้างล่างแปลกมาก มีเศษโลหะเก่าปะปน",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดตามจังหวะพลั่ว — สม่ำเสมอคือกุญแจ",
	  "events": [
		{ "desc": "เจอท่อเก่าที่ซ่อนอยู่ ผู้จัดการให้โบนัสพิเศษ", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "น้ำเสียพุ่งใส่ ต้องล้างตัวนาน", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id":  8, "name": "ตัดหญ้า",
	  "reward": 160, "energy_cost": 14, "hours": 3,
	  "desc": "ตัดหญ้าในสวนสาธารณะ",
	  "flavor": "หญ้าดิจิทัลปลอมปนกับของจริง เครื่องตัดหญ้ามีปัญหา",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะสม่ำเสมอ — อย่าให้เครื่องดับ",
	  "events": [
		{ "desc": "ผู้จัดการสวนพอใจ จ้างงานวันถัดไปด้วย", "text_color": "green", "money_mod": 50, "energy_mod": 0 },
		{ "desc": "เครื่องตัดหญ้าดับกลางทาง ต้องใช้มีดเกี่ยวแทน", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id":  9, "name": "เก็บขยะ",
	  "reward": 130, "energy_cost": 11, "hours": 3,
	  "desc": "เก็บขยะในย่านพักอาศัย",
	  "flavor": "ถุงขยะบางถุงหนักมากผิดปกติ แต่ไม่ถามดีกว่า",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะยก-โยน — ให้ครบทุกจุดก็พอ",
	  "events": [
		{ "desc": "เจอของมีค่าในขยะ ชาวบ้านให้ขอบคุณด้วยเงิน", "text_color": "green", "money_mod": 70, "energy_mod": 0 },
		{ "desc": "ขยะแพทย์ปะปนมา ต้องส่งพิเศษ เสียเวลา", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 10, "name": "คนขับรถรับจ้าง",
	  "reward": 250, "energy_cost": 14, "hours": 4,
	  "desc": "รับส่งผู้โดยสารทั่วเมือง",
	  "flavor": "ผู้โดยสารคนหนึ่งพูดโทรศัพท์ตลอด อีกคนหลับตลอดเส้นทาง",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 ขับหลบการจราจร — ถึงเร็ว ได้เพิ่ม",
	  "events": [
		{ "desc": "ผู้โดยสาร VIP ให้ทิปก้อนใหญ่", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "รถติดหนัก ผู้โดยสารไม่พอใจ ลดคะแนน", "text_color": "red", "money_mod": -30, "energy_mod": -5 },
	  ] },

	{ "id": 11, "name": "ซ่อมคอมพิวเตอร์",
	  "reward": 350, "energy_cost": 16, "hours": 3,
	  "desc": "ซ่อมคอมพิวเตอร์และอุปกรณ์ให้ลูกค้า",
	  "flavor": "ลูกค้าบอกว่า 'มันเปิดไม่ติด' แต่จริงๆ แค่ไม่ได้เสียบปลั๊ก",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อสายให้ถูกสี — ครบเร็วได้โบนัส",
	  "events": [
		{ "desc": "ลูกค้าประทับใจ แนะนำเพื่อนมาอีก 2 คน", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "ซ่อมเสร็จแต่ทำส่วนอื่นพัง ต้องซ่อมต่อ", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 12, "name": "ติดตั้งกล้องวงจรปิด",
	  "reward": 400, "energy_cost": 18, "hours": 4,
	  "desc": "ติดตั้งระบบกล้องในอาคาร",
	  "flavor": "เจ้าของอาคารต้องการกล้องทุกมุม รวมถึงมุมที่ปกติไม่ควรมี",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 เดินสายกล้องให้ครบวงจร",
	  "events": [
		{ "desc": "ระบบทำงานได้ดีกว่าที่คาด ลูกค้าจ่ายโบนัส", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "สายพันกันยุ่ง ต้องรื้อทำใหม่บางส่วน", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 13, "name": "สอนพิเศษ",
	  "reward": 300, "energy_cost": 14, "hours": 3,
	  "desc": "สอนเด็กอายุ 12 ปีเรื่องคณิตศาสตร์",
	  "flavor": "เด็กฉลาดมาก แต่ถามคำถามที่ตอบยากกว่าครู",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำขั้นตอนการสอน — จับคู่โจทย์และคำตอบ",
	  "events": [
		{ "desc": "เด็กสอบผ่าน ผู้ปกครองให้โบนัส", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "เด็กไม่ตั้งใจ ต้องอธิบายซ้ำหลายรอบ", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 14, "name": "ดูแลเด็ก",
	  "reward": 250, "energy_cost": 12, "hours": 4,
	  "desc": "เลี้ยงเด็กเล็กให้คู่ที่ออกไปทำงาน",
	  "flavor": "เด็กสองคนพลังงานมหาศาล หนึ่งคนขึ้นตู้เย็น อีกคนวาดผนัง",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำว่าเด็กต้องการอะไร — ตอบสนองให้ถูก",
	  "events": [
		{ "desc": "เด็กๆ ชอบมาก ผู้ปกครองจ้างซ้ำ", "text_color": "green", "money_mod": 70, "energy_mod": 0 },
		{ "desc": "เด็กซนมาก ของแตกหลายชิ้น", "text_color": "red", "money_mod": -50, "energy_mod": -10 },
	  ] },

	{ "id": 15, "name": "สอดแนมให้จ้าง",
	  "reward": 500, "energy_cost": 20, "hours": 4,
	  "desc": "ติดตามเป้าหมายและรายงานกิจกรรม",
	  "flavor": "เป้าหมายหยุดที่ร้านเดิมทุกวัน แต่วันนี้เดินต่างทาง",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ติดตามโดยไม่ถูกจับได้ — จังหวะสำคัญ",
	  "events": [
		{ "desc": "ได้ข้อมูลสำคัญ ผู้ว่าจ้างให้โบนัส", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "เป้าหมายรู้ตัว ต้องหลบหนี เหนื่อยมาก", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
	  ] },

	{ "id": 16, "name": "ทำงานให้เจ้าหนี้",
	  "reward": 600, "energy_cost": 25, "hours": 3,
	  "desc": "งานลึกลับที่เจ้าหนี้ต้องการ ลดหนี้ได้พิเศษ",
	  "flavor": "พวกเขาไม่บอกชื่อ แค่บอกว่า 'ทำตามที่บอก อย่าถาม'",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ทำตามคำสั่งทันที — ช้าคือแพ้",
	  "events": [
		{ "desc": "งานสำเร็จ เจ้าหนี้ลดดอกเบี้ยให้วันนี้", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "งานยากกว่าที่คิด ต้องทำซ้ำ", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
	  ] },

	{ "id": 17, "name": "แบกของในตลาด",
	  "reward": 200, "energy_cost": 20, "hours": 4,
	  "desc": "ขนสินค้าในตลาดกลางคืน",
	  "flavor": "กลิ่นอาหาร เสียงต่อรอง แสงนีออนสีส้ม",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะแบก — เดินสม่ำเสมอ",
	  "events": [
		{ "desc": "พ่อค้าใจดีให้ข้าวฟรีด้วย", "text_color": "green", "money_mod": 0, "energy_mod": 8 },
		{ "desc": "ของหนักกว่าที่บอก หลังระบม", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 18, "name": "รับส่งผู้โดยสาร VIP",
	  "reward": 380, "energy_cost": 16, "hours": 3,
	  "desc": "ขับรถรับส่ง VIP ตามเส้นทางลับ",
	  "flavor": "ผู้โดยสารไม่พูดแม้แต่คำเดียว แต่ให้เส้นทางผ่านแอปเท่านั้น",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 ขับอย่างลื่นไหล — VIP ไม่ชอบสะดุด",
	  "events": [
		{ "desc": "VIP ติดต่อกลับมา มีงานพิเศษให้อีก", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "เส้นทางถูกบล็อก ต้องอ้อมไกล", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 19, "name": "ซ่อมแอร์",
	  "reward": 320, "energy_cost": 15, "hours": 3,
	  "desc": "ซ่อมเครื่องปรับอากาศในอพาร์ตเมนต์",
	  "flavor": "แอร์เก่ามาก รุ่นปี 2035 อะไหล่หายากมาก",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อสายแอร์ให้ถูก — สีต้องตรง",
	  "events": [
		{ "desc": "ซ่อมได้ด้วยของที่มี เจ้าของดีใจมาก", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "ต้องหาอะไหล่นอกเวลา เสียเวลาและแรง", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 20, "name": "แปลภาษา",
	  "reward": 280, "energy_cost": 11, "hours": 2,
	  "desc": "แปลเอกสารด่วนให้บริษัท",
	  "flavor": "บางประโยคในเอกสารมีความหมายสองนัย ใช้อันไหนดี",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำคำศัพท์และจับคู่ความหมาย",
	  "events": [
		{ "desc": "ลูกค้าพอใจคุณภาพ จ้างงานต่อ", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "แปลคำสำคัญผิด ต้องแก้ไข เสียเวลา", "text_color": "red", "money_mod": -50, "energy_mod": -5 },
	  ] },

	{ "id": 21, "name": "ขนยาเถื่อน",
	  "reward": 450, "energy_cost": 18, "hours": 3,
	  "desc": "ขนสิ่งของต้องห้ามข้ามย่าน ความเสี่ยงสูง",
	  "flavor": "กระเป๋าปิดผนึก บอกว่าอย่าเปิด แต่กลิ่นแปลก",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 แอบผ่านจุดตรวจ — อย่าให้โดนจับ",
	  "events": [
		{ "desc": "ผ่านได้โดยไม่มีปัญหา ได้โบนัสพิเศษ", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "โดนตรวจ ต้องวิ่งหนี เหนื่อยมาก", "text_color": "red", "money_mod": 0, "energy_mod": -20 },
	  ] },

	{ "id": 22, "name": "ยามคุมฝูงชน",
	  "reward": 350, "energy_cost": 20, "hours": 5,
	  "desc": "รักษาความปลอดภัยในงานคอนเสิร์ต",
	  "flavor": "ฝูงชนร้อยคนบีบเข้าทางเดียว เสียงดังจนหูอื้อ",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองทันที — สกัดก่อนเหตุการณ์บานปลาย",
	  "events": [
		{ "desc": "ควบคุมสถานการณ์ได้ดี หัวหน้าให้โบนัส", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "ถูกฝูงชนเบียด เจ็บนิดหน่อย", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 23, "name": "เขียนโค้ด",
	  "reward": 450, "energy_cost": 17, "hours": 4,
	  "desc": "เขียน script ให้บริษัท startup",
	  "flavor": "บอกว่า 'งานง่าย' แต่ spec เปลี่ยนทุกชั่วโมง",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อ logic ให้ถูก — bug จะทำให้เสียคะแนน",
	  "events": [
		{ "desc": "โค้ดรันได้ดี ลูกค้าขอ feature เพิ่ม จ่ายเพิ่ม", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "มี bug ซ่อนอยู่ ต้อง debug ยาว", "text_color": "red", "money_mod": -50, "energy_mod": -10 },
	  ] },

	{ "id": 24, "name": "รักษาความลับ",
	  "reward": 550, "energy_cost": 22, "hours": 4,
	  "desc": "เฝ้าสถานที่ลับ อย่าให้ใครเข้า",
	  "flavor": "ไม่มีใครบอกว่าข้างในมีอะไร แต่เสียงแปลกๆ มาตลอดคืน",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ตรวจตรารอบทิศ — จับจังหวะให้ดี",
	  "events": [
		{ "desc": "ไม่มีอะไรผิดปกติ ได้โบนัสเพราะทำดี", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "มีคนพยายามแอบเข้า เหนื่อยในการรับมือ", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
	  ] },

	{ "id": 25, "name": "ทดสอบเกม VR",
	  "reward": 340, "energy_cost": 13, "hours": 3,
	  "desc": "ทดสอบเกม VR ใหม่ก่อนวางขาย",
	  "flavor": "กราฟิกสวย แต่มีบั๊กที่ทำให้รู้สึกคลื่นไส้ในรอบที่สาม",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองต่อ event ในเกม VR",
	  "events": [
		{ "desc": "เจอบั๊กสำคัญ ทีมให้โบนัส Bug Bounty", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "VR ทำให้คลื่นไส้ ต้องหยุดพักบ่อย", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 26, "name": "นักดนตรีข้างถนน",
	  "reward": 160, "energy_cost": 10, "hours": 2,
	  "desc": "เล่นดนตรีบนถนนสายนีออน",
	  "flavor": "บางคนหยุดฟัง บางคนเดินผ่าน แต่เงินในหมวกค่อยๆ เพิ่ม",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดตามจังหวะโน้ต ให้เพลงไหลลื่น",
	  "events": [
		{ "desc": "นักธุรกิจผ่านมาใส่เงินก้อนใหญ่", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "ฝนตก คนหายไปหมด", "text_color": "red", "money_mod": -30, "energy_mod": -5 },
	  ] },

	{ "id": 27, "name": "ถ่ายรูปรับจ้าง",
	  "reward": 350, "energy_cost": 14, "hours": 3,
	  "desc": "ถ่ายรูปงานแต่งงานเล็กๆ",
	  "flavor": "คู่บ่าวสาวในชุดไซเบอร์พังค์ ฉากหลังเป็นท้องฟ้านีออน",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำท่าทางและจัดองค์ประกอบให้ถูก",
	  "events": [
		{ "desc": "รูปออกมาสวยมาก ลูกค้าให้ทิปหนัก", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "แบตกล้องหมด ต้องขอยืมมือถือลูกค้า", "text_color": "red", "money_mod": -50, "energy_mod": -5 },
	  ] },

	{ "id": 28, "name": "เก็บกวาดคลังสินค้า",
	  "reward": 190, "energy_cost": 16, "hours": 3,
	  "desc": "ทำความสะอาดคลังสินค้าขนาดใหญ่",
	  "flavor": "คลังมืด มีหนูวิ่ง และของประหลาดที่ไม่รู้ว่าทิ้งหรือเก็บ",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะกวาด — ทำซ้ำๆ ให้สม่ำเสมอ",
	  "events": [
		{ "desc": "เจอกล่องของมีค่าที่หายไปนาน เจ้าของให้รางวัล", "text_color": "green", "money_mod": 80, "energy_mod": 0 },
		{ "desc": "ฝุ่นเยอะมาก ไอจนต้องหยุดพัก", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 29, "name": "ส่งข้อความลับ",
	  "reward": 400, "energy_cost": 15, "hours": 2,
	  "desc": "ส่งข้อความถึงบุคคลที่ระบุโดยไม่ให้ใครรู้",
	  "flavor": "ข้อความเข้ารหัส ผู้รับต้องยืนยันตัวตนด้วยรหัสลับ",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ส่งโดยไม่ถูกสังเกต — เลือกเส้นทางให้ดี",
	  "events": [
		{ "desc": "ส่งสำเร็จ ได้รับโบนัสพิเศษ", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "ถูกติดตาม ต้องอ้อมหลายรอบ", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 30, "name": "เทรนเนอร์ส่วนตัว",
	  "reward": 320, "energy_cost": 15, "hours": 2,
	  "desc": "ฝึกออกกำลังกายให้ลูกค้า",
	  "flavor": "ลูกค้าบอกว่าต้องการลดน้ำหนัก แต่มาสายและขอน้ำดื่มตลอด",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 กดจังหวะการออกกำลังกาย ให้ครบ rep",
	  "events": [
		{ "desc": "ลูกค้าพัฒนาเห็นชัด นัดซ้อมเพิ่มและจ่ายเพิ่ม", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "ลูกค้าหมดแรงกลางคัน ต้องดูแลพิเศษ", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 31, "name": "ล่ามในการประชุม",
	  "reward": 450, "energy_cost": 18, "hours": 3,
	  "desc": "แปลภาษาสดในการประชุมลับ",
	  "flavor": "ทุกคำที่แปลมีผลต่อดีลมูลค่าหลายล้าน ต้องแม่นยำ",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำและจับคู่คำพูดได้แม่นยำ",
	  "events": [
		{ "desc": "แปลได้ราบรื่น ดีลสำเร็จ ได้รับโบนัส", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "ผิดพลาดในคำศัพท์เฉพาะ ลูกค้าต้องแก้ไขกันเอง", "text_color": "red", "money_mod": -80, "energy_mod": -8 },
	  ] },

	{ "id": 32, "name": "เจ้าหน้าที่รักษาความปลอดภัย VIP",
	  "reward": 550, "energy_cost": 22, "hours": 4,
	  "desc": "คุ้มครอง VIP ในงานสำคัญ",
	  "flavor": "VIP นิ่งแต่ตาแลหน้าตลอด เหมือนรู้ว่ามีบางอย่างผิดปกติ",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตอบสนองทันทีต่อภัยคุกคาม",
	  "events": [
		{ "desc": "ตรวจพบผู้ต้องสงสัยก่อน รับโบนัส", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "VIP เดินออกจากเส้นทางป้องกัน ต้องตามจนเหนื่อย", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 33, "name": "ออกแบบโปสเตอร์",
	  "reward": 400, "energy_cost": 16, "hours": 3,
	  "desc": "ออกแบบโปสเตอร์งานอีเวนต์ใต้ดิน",
	  "flavor": "ลูกค้าบอกแค่ว่า 'ให้มันดูอันตราย' ส่วนที่เหลือแล้วแต่เรา",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำ design brief และจัดวาง element",
	  "events": [
		{ "desc": "ลูกค้าชอบมาก ขอสั่งทำอีกชุด", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "ลูกค้าเปลี่ยนใจหลายครั้ง", "text_color": "red", "money_mod": 0, "energy_mod": -8 },
	  ] },

	{ "id": 34, "name": "ดูแลเครื่องจักรในโรงงาน",
	  "reward": 380, "energy_cost": 20, "hours": 4,
	  "desc": "เฝ้าดูแลสายพานการผลิตในโรงงาน",
	  "flavor": "เสียงเครื่องจักรดังตลอด 4 ชั่วโมง หูอื้อตอนออกมา",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ กดหยุดเครื่องทันทีเมื่อมีปัญหา",
	  "events": [
		{ "desc": "สายพานขัดข้อง ตรวจเจอและแก้ได้ทัน รับโบนัส", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "เครื่องร้อนจัด ต้องหยุดพักระบายความร้อน", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 35, "name": "นักสู้รับจ้าง",
	  "reward": 900, "energy_cost": 45, "hours": 2,
	  "desc": "ชกมวยในสนามใต้ดินเพื่อเงิน",
	  "flavor": "กฎเดียวในสนามนี้คือไม่มีกฎ และคนดูต้องการเลือด",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ หลบและโต้กลับทันทีที่เห็นช่อง",
	  "events": [
		{ "desc": "คู่ต่อสู้อ่อนกว่าที่คิด ชนะเร็ว ได้โบนัส", "text_color": "green", "money_mod": 300, "energy_mod": 0 },
		{ "desc": "โดนหมัดกลางหน้า เจ็บมาก แต่ยังชนะได้", "text_color": "red", "money_mod": 0, "energy_mod": -20 },
	  ] },

	{ "id": 36, "name": "ทำลายหลักฐาน",
	  "reward": 600, "energy_cost": 24, "hours": 3,
	  "desc": "ลบข้อมูลออกจากระบบโดยไม่ให้รู้ตัว",
	  "flavor": "ข้อมูลที่ต้องลบมีชื่อของใครหลายคน รวมถึงชื่อที่คุ้นหู",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 แฮกระบบเงียบๆ — อย่าทริกเกอร์ alarm",
	  "events": [
		{ "desc": "ลบได้สะอาด ไม่มีร่องรอย ได้โบนัส", "text_color": "green", "money_mod": 200, "energy_mod": 0 },
		{ "desc": "ระบบ alert เกือบดัง ต้องรีบออก", "text_color": "red", "money_mod": 0, "energy_mod": -15 },
	  ] },

	{ "id": 37, "name": "ซ่อมระบบไฟ",
	  "reward": 350, "energy_cost": 17, "hours": 3,
	  "desc": "ซ่อมวงจรไฟฟ้าในอาคารที่ดับ",
	  "flavor": "ตู้ไฟเก่ามาก สายพันกันยุ่ง ใครต่อไว้แบบนี้",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อสายไฟให้ถูกวงจร — ผิดอาจช็อต",
	  "events": [
		{ "desc": "ซ่อมเสร็จ ไฟทั้งตึกติด เจ้าของตึกดีใจมาก", "text_color": "green", "money_mod": 100, "energy_mod": 0 },
		{ "desc": "โดนไฟฟ้าเบาๆ กระตุกตัวน่ากลัว", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 38, "name": "ซ่อมโดรน",
	  "reward": 420, "energy_cost": 18, "hours": 3,
	  "desc": "ซ่อมโดรนสำหรับงานส่งของ",
	  "flavor": "โดรนตกกลางการจัดส่ง ของข้างในยังสมบูรณ์แต่ตัวโดรนยับ",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อวงจรโดรน — ทุก port ต้องถูกต้อง",
	  "events": [
		{ "desc": "โดรนบินดีกว่าเดิม เจ้าของจ่ายเพิ่ม", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "ซ่อมแล้วยังมีปัญหา ต้องทำซ้ำ", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 39, "name": "รายงานข่าวลับ",
	  "reward": 480, "energy_cost": 19, "hours": 3,
	  "desc": "รวบรวมข้อมูลข่าวที่คนอื่นไม่รู้",
	  "flavor": "แหล่งข่าวกระซิบผ่านระบบเสียงเข้ารหัส",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ฟังอย่างลับๆ — จับจังหวะให้ดี",
	  "events": [
		{ "desc": "ข่าวใหญ่ บรรณาธิการให้โบนัสพิเศษ", "text_color": "green", "money_mod": 160, "energy_mod": 0 },
		{ "desc": "แหล่งข่าวเตือนว่าถูกจับตา ต้องระวัง", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 40, "name": "ส่งเอกสารลับ",
	  "reward": 360, "energy_cost": 14, "hours": 2,
	  "desc": "ส่งเอกสารลับให้ผู้รับที่ระบุ",
	  "flavor": "ซองผนึกขี้ผึ้ง มีตราประทับที่ไม่เคยเห็นมาก่อน",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 ส่งให้ถึงมือผู้รับโดยตรง — ระวังคนตาม",
	  "events": [
		{ "desc": "ผู้รับมอบสิ่งตอบแทนพิเศษ", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "ถูกติดตามระหว่างทาง ต้องหลบ", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 41, "name": "ขับรถขนสินค้าอันตราย",
	  "reward": 500, "energy_cost": 20, "hours": 5,
	  "desc": "ขนวัตถุอันตรายข้ามเขตเมือง",
	  "flavor": "กล่องมีสัญลักษณ์ biohazard แต่ลูกค้าบอกว่า 'ไม่เป็นไร'",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 ขับระวัง — สินค้าไม่ทนแรงสั่นสะเทือน",
	  "events": [
		{ "desc": "ส่งถึงปลายทางปลอดภัย ได้โบนัสพิเศษ", "text_color": "green", "money_mod": 180, "energy_mod": 0 },
		{ "desc": "ถนนขรุขระ ต้องช้าลงมาก", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 42, "name": "สอบสวนแทน",
	  "reward": 520, "energy_cost": 21, "hours": 4,
	  "desc": "รับจ้างหาข้อมูลเกี่ยวกับบุคคลที่ระบุ",
	  "flavor": "ชื่อที่ให้มาเป็นนามแฝง ต้องค้นหาตัวตนจริงเอง",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำข้อมูลและโยงเส้นทาง",
	  "events": [
		{ "desc": "เจอเบาะแสสำคัญ ผู้ว่าจ้างพอใจมาก", "text_color": "green", "money_mod": 160, "energy_mod": 0 },
		{ "desc": "ข้อมูลขัดแย้งกัน ต้องตรวจสอบซ้ำ", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 43, "name": "แฮกระบบรักษาความปลอดภัย",
	  "reward": 650, "energy_cost": 26, "hours": 4,
	  "desc": "เจาะระบบรักษาความปลอดภัยในอาคาร",
	  "flavor": "ระบบเก่าที่มีช่องโหว่ แต่ก็มีระบบตอบโต้อัตโนมัติ",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อสายข้ามระบบ — อย่าให้ alarm ดัง",
	  "events": [
		{ "desc": "เจาะได้เงียบ ลูกค้าจ่ายเต็มบวกโบนัส", "text_color": "green", "money_mod": 220, "energy_mod": 0 },
		{ "desc": "ระบบ countermeasure ทำงาน ต้องรีบออก", "text_color": "red", "money_mod": -50, "energy_mod": -15 },
	  ] },

	{ "id": 44, "name": "ซ่อมยานพาหนะ",
	  "reward": 380, "energy_cost": 17, "hours": 3,
	  "desc": "ซ่อมรถหรือยานพาหนะให้ลูกค้า",
	  "flavor": "รถสมัยใหม่มีวงจรซับซ้อน แต่ปัญหาเดิมๆ ยังอยู่",
	  "minigame_type": "wire",
	  "minigame_hint": "🔌 ต่อวงจรรถ — ถูกต้องเพื่อให้เครื่องติด",
	  "events": [
		{ "desc": "ซ่อมได้ดีเยี่ยม เจ้าของรถแนะนำเพื่อนมา", "text_color": "green", "money_mod": 120, "energy_mod": 0 },
		{ "desc": "ปัญหาซับซ้อนกว่าที่คิด ต้องสั่งชิ้นส่วน", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 45, "name": "ลาดตระเวนย่านอันตราย",
	  "reward": 420, "energy_cost": 19, "hours": 4,
	  "desc": "เดินลาดตระเวนในย่านที่มีปัญหา",
	  "flavor": "ย่านนี้มีกลุ่มต่างๆ ที่ไม่ไว้ใจกัน ต้องระวังทุกก้าว",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 ลาดตระเวนโดยไม่สร้างความสนใจ",
	  "events": [
		{ "desc": "ไม่มีเหตุการณ์ ได้รับโบนัสความเป็นมืออาชีพ", "text_color": "green", "money_mod": 130, "energy_mod": 0 },
		{ "desc": "เจอกลุ่มที่ต้องการการเจรจา เหนื่อยแรง", "text_color": "red", "money_mod": 0, "energy_mod": -13 },
	  ] },

	{ "id": 46, "name": "ขนย้ายสิ่งของ",
	  "reward": 230, "energy_cost": 18, "hours": 3,
	  "desc": "ช่วยคนย้ายบ้านในตึกสูง",
	  "flavor": "ลิฟต์เสีย ต้องขึ้นชั้น 12 ด้วยบันได",
	  "minigame_type": "rhythm",
	  "minigame_hint": "🎵 จังหวะก้าวบันได — ไม่หยุดไม่หล่น",
	  "events": [
		{ "desc": "เจ้าของบ้านใจดี เลี้ยงข้าวและให้โบนัส", "text_color": "green", "money_mod": 70, "energy_mod": 5 },
		{ "desc": "ของหนักกว่าที่บอก บางชิ้นต้องขึ้นสองรอบ", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 47, "name": "รักษาการณ์ชายแดนเขต",
	  "reward": 480, "energy_cost": 22, "hours": 6,
	  "desc": "ยืนเฝ้าจุดเข้า-ออกระหว่างเขต",
	  "flavor": "ทุกคนที่ผ่านมองเราต่างๆ กัน บางคนกลัว บางคนเมิน",
	  "minigame_type": "reaction",
	  "minigame_hint": "⚡ ตรวจสอบทุกคนที่ผ่าน — จับคนผิดปกติ",
	  "events": [
		{ "desc": "จับผู้ต้องสงสัยได้ ได้รับการยกย่องและโบนัส", "text_color": "green", "money_mod": 150, "energy_mod": 0 },
		{ "desc": "ยืนนาน ขาล้า แต่ก็ผ่านไป", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 48, "name": "สอนวิชาเอาตัวรอด",
	  "reward": 360, "energy_cost": 16, "hours": 3,
	  "desc": "สอนทักษะการเอาตัวรอดในเมืองให้กลุ่มเยาวชน",
	  "flavor": "เด็กๆ ตื่นเต้น ถามคำถามที่ยากกว่าที่คาด",
	  "minigame_type": "memory",
	  "minigame_hint": "🧠 จำลำดับทักษะ — สอนให้ถูกขั้นตอน",
	  "events": [
		{ "desc": "เด็กเรียนรู้ได้ดีมาก ผู้ปกครองส่งโบนัส", "text_color": "green", "money_mod": 110, "energy_mod": 0 },
		{ "desc": "เด็กซนเกินไป ต้องใจแข็งตลอดคลาส", "text_color": "red", "money_mod": 0, "energy_mod": -10 },
	  ] },

	{ "id": 49, "name": "นำทางในเมืองมืด",
	  "reward": 440, "energy_cost": 20, "hours": 4,
	  "desc": "นำลูกค้าผ่านย่านใต้ดินที่ซับซ้อน",
	  "flavor": "ย่านนี้ไม่มีบนแผนที่ทางการ แต่คนในย่านรู้จักกันหมด",
	  "minigame_type": "delivery",
	  "minigame_hint": "🚗 นำทางผ่านเขาวงกต — จำเส้นทาง",
	  "events": [
		{ "desc": "ลูกค้าตื่นเต้นกับประสบการณ์ ให้โบนัสใหญ่", "text_color": "green", "money_mod": 140, "energy_mod": 0 },
		{ "desc": "เส้นทางเปลี่ยนเพราะมีเหตุ ต้องวนหาทางใหม่", "text_color": "red", "money_mod": 0, "energy_mod": -12 },
	  ] },

	{ "id": 50, "name": "ทำลายข้อมูลออกซิเจน",
	  "reward": 700, "energy_cost": 30, "hours": 3,
	  "desc": "งานระดับสูง — ลบข้อมูลสำคัญก่อนที่จะตกไปถึงมือศัตรู",
	  "flavor": "มีเวลาไม่มาก ระบบกำลังจะ crash ทุกวินาทีมีความหมาย",
	  "minigame_type": "stealth",
	  "minigame_hint": "👁 เข้าถึงข้อมูล ลบ และออกก่อนถูกจับ",
	  "events": [
		{ "desc": "ลบสำเร็จก่อนกำหนด ได้รับโบนัสฉุกเฉิน", "text_color": "green", "money_mod": 250, "energy_mod": 0 },
		{ "desc": "เกือบไม่ทัน เหนื่อยมากแต่สำเร็จ", "text_color": "red", "money_mod": 0, "energy_mod": -18 },
	  ] },
]

## ─── PROCESS (clock) ─────────────────────────────────────────────────────────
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
	_minigame_types_done_today.clear()  ## NEW: reset type tracking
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
			## FIX: ลด interest 5%→3% เพื่อให้ชนะได้จริงใน 7 วัน
			## (total debt after 7 days ~$7,370 vs earnings ~$7,500+ ถ้าเล่นดี)
			debt_interest_rate = 0.03; max_days = 7; max_energy = 100.0
			energy = 100.0; total_debt = 6000.0; debt_remaining = 6000.0
		"hard":
			## FIX: ลด interest 9%→5% — ชนะได้ถ้าเล่นมินิเกมดี (ต้องได้โบนัส)
			debt_interest_rate = 0.05; max_days = 5; max_energy = 80.0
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
	## Track minigame type played today
	for j in all_jobs:
		if j["id"] == picked_id:
			var mg_type: String = j.get("minigame_type", "rhythm")
			if not (mg_type in _minigame_types_done_today):
				_minigame_types_done_today.append(mg_type)
			break

	_used_job_ids_today.append(picked_id)
	_today_job_ids.erase(picked_id)

	## If daily limit reached, clear visible jobs
	if is_daily_limit_reached():
		_today_job_ids.clear()
		return

	## Build pool excluding used IDs and already-seen types (prefer variety)
	var used_all: Array[int] = _used_job_ids_today.duplicate()
	used_all.append_array(_today_job_ids)

	## Prefer jobs with untried minigame types
	var preferred: Array[int] = []
	var fallback: Array[int]  = []
	for j in all_jobs:
		if not (j["id"] in used_all):
			var mg: String = j.get("minigame_type", "rhythm")
			if not (mg in _minigame_types_done_today):
				preferred.append(j["id"])
			else:
				fallback.append(j["id"])

	preferred.shuffle()
	fallback.shuffle()
	var candidates: Array[int] = preferred + fallback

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

## NEW: Check if player has done all 6 minigame types today
func is_daily_limit_reached() -> bool:
	return _minigame_types_done_today.size() >= 6

## NEW: Get which minigame types are still available today
func get_remaining_types_today() -> Array[String]:
	var all_types: Array[String] = ["rhythm", "delivery", "memory", "wire", "stealth", "reaction"]
	var remaining: Array[String] = []
	for t in all_types:
		if not (t in _minigame_types_done_today):
			remaining.append(t)
	return remaining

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
	daily_events.clear()
	_minigame_types_done_today.clear()  ## NEW: reset on rest
	_generate_day_jobs(); day_changed.emit()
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
	_minigame_types_done_today.clear()  ## NEW: reset on new game
	_clock_running = true; _time_accumulator = 0.0
	_apply_difficulty(); _generate_day_jobs()
