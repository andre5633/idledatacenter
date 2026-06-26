extends Control

# Cores de cada tier de equipamento (18 tiers)
const CORES: Array[Color] = [
	Color(0.25, 0.55, 1.0),   Color(0.15, 0.35, 0.85),  Color(0.0, 0.82, 0.92),
	Color(1.0, 0.78, 0.08),   Color(0.18, 0.82, 0.32),  Color(0.0, 0.62, 0.52),
	Color(0.62, 0.18, 0.92),  Color(0.92, 0.12, 0.22),  Color(1.0, 0.48, 0.04),
	Color(0.82, 0.04, 0.52),  Color(0.4,  1.0,  0.82),  Color(0.28, 0.70, 0.08),
	Color(0.95, 0.95, 0.08),  Color(0.08, 0.52, 1.0),   Color(0.70, 0.70, 0.75),
	Color(0.52, 0.08, 1.0),   Color(1.0,  0.95, 0.42),  Color(1.0, 0.12, 1.0),
]

const NOMES: Array[String] = [
	"SRVR","RACK","COOL","GEN","SALA","ANDR","DC","MCLUS",
	"CAMP","CLOUD","ZONA","CONT","REDE","SAT","LNR","NUVM","ESTR","MEGA",
]

var equipamentos: Array = []
var _blink: bool = false
var _scan_y: float = 0.0

func _ready() -> void:
	set_process(true)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	t.timeout.connect(func(): _blink = not _blink)
	add_child(t)


func _process(delta: float) -> void:
	_scan_y = fmod(_scan_y + delta * 38.0, max(size.y + 1.0, 1.0))
	queue_redraw()


func atualizar(eqs: Array) -> void:
	equipamentos = eqs


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return

	var font: Font = ThemeDB.fallback_font

	# ── Fundo ──────────────────────────────────────────────────────────────
	draw_rect(Rect2(0.0, 0.0, w, h), Color(0.04, 0.05, 0.09))

	# Grade de pontos (cyberpunk grid)
	var gs: float = 22.0
	for gx in range(0, int(w) + 1, int(gs)):
		for gy in range(0, int(h) + 1, int(gs)):
			draw_circle(Vector2(gx, gy), 0.8, Color(0.15, 0.2, 0.3, 0.55))

	# Linha de scan animada
	draw_line(Vector2(0.0, _scan_y), Vector2(w, _scan_y),
		Color(0.3, 0.65, 1.0, 0.06), 2.0)

	# ── Chão ───────────────────────────────────────────────────────────────
	var floor_y: float = h - 24.0
	draw_rect(Rect2(0.0, floor_y, w, 2.0), Color(0.2, 0.45, 0.75, 0.5))
	# Reflexo no chão
	draw_rect(Rect2(0.0, floor_y + 2.0, w, 6.0),
		Color(0.1, 0.2, 0.4, 0.15))

	# ── Equipamentos ───────────────────────────────────────────────────────
	var desbloqueados: Array = []
	for i in range(min(equipamentos.size(), CORES.size())):
		if equipamentos[i].quantidade > 0:
			desbloqueados.append(i)

	if desbloqueados.is_empty():
		draw_string(font, Vector2(w * 0.18, h * 0.55),
			"Compre seu primeiro servidor!", HORIZONTAL_ALIGNMENT_LEFT,
			-1, 11, Color(0.28, 0.32, 0.42))
		return

	# Mostra no máximo 10 torres (as mais avançadas)
	if desbloqueados.size() > 10:
		desbloqueados = desbloqueados.slice(desbloqueados.size() - 10)

	var count: int = desbloqueados.size()
	var slot_w: float = min(56.0, w / float(count))
	var total_w: float = slot_w * count
	var start_x: float = (w - total_w) * 0.5
	var max_h: float = floor_y - 4.0
	var max_niveis: int = 9
	var nivel_h: float = max_h / float(max_niveis)

	for idx in range(count):
		var eq_i: int = desbloqueados[idx]
		var eq = equipamentos[eq_i]
		var cor: Color = CORES[eq_i]
		var x: float = start_x + float(idx) * slot_w
		var tw: float = slot_w - 5.0

		# Cálculo de níveis (escala logarítmica base 2)
		var niveis: int = 1
		if eq.quantidade > 1:
			niveis = int(floor(log(float(eq.quantidade)) / log(2.0))) + 1
		niveis = clamp(niveis, 1, max_niveis)

		# ── Blocos da torre ──────────────────────────────────────────────
		for n in range(niveis):
			var by: float = floor_y - float(n + 1) * nivel_h
			var bh: float = nivel_h - 2.0
			var blk_col: Color = cor.darkened(float(n) * 0.06)

			# Bloco principal
			draw_rect(Rect2(x + 2.0, by, tw - 4.0, bh), blk_col)

			# Borda superior (highlight)
			draw_line(Vector2(x + 2.0, by), Vector2(x + tw - 2.0, by),
				blk_col.lightened(0.35), 1.0)

			# Slots internos (linhas horizontais)
			var n_slots: int = clamp(int(bh / 5.0), 1, 3)
			for s in range(n_slots):
				var sy: float = by + 3.0 + float(s) * (bh - 5.0) / float(max(n_slots, 1))
				draw_rect(Rect2(x + 5.0, sy, tw - 10.0, 1.2),
					blk_col.darkened(0.25))

		# ── LED no topo ──────────────────────────────────────────────────
		var top_y: float = floor_y - float(niveis) * nivel_h + nivel_h * 0.3
		var led_col: Color = cor.lightened(0.55) if _blink else cor.darkened(0.15)
		draw_circle(Vector2(x + tw * 0.5 + 2.0, top_y), 2.8, led_col)
		# Glow difuso
		draw_circle(Vector2(x + tw * 0.5 + 2.0, top_y), 5.5,
			Color(led_col.r, led_col.g, led_col.b, 0.22))

		# Estrela dourada para 100+
		if eq.quantidade >= 100:
			draw_circle(Vector2(x + tw * 0.5 + 2.0, top_y - 8.0),
				3.5, Color(1.0, 0.88, 0.0))

		# ── Base ─────────────────────────────────────────────────────────
		draw_rect(Rect2(x, floor_y, tw, 3.0), cor.darkened(0.25))

		# ── Textos abaixo do chão ─────────────────────────────────────────
		# Nome (baseline ~7px abaixo do topo do texto a font_size=8)
		draw_string(font, Vector2(x + 2.0, floor_y + 12.0),
			NOMES[eq_i], HORIZONTAL_ALIGNMENT_CENTER,
			int(tw), 8, cor.lightened(0.2))

		# Quantidade
		var qtd_str: String = (Utils.formatar_numero(float(eq.quantidade))
			if eq.quantidade >= 1000 else str(eq.quantidade))
		draw_string(font, Vector2(x + 2.0, floor_y + 22.0),
			qtd_str, HORIZONTAL_ALIGNMENT_CENTER,
			int(tw), 9, Color.WHITE)
