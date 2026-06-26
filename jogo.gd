extends Control

# ─── Constantes ────────────────────────────────────────────────────────────────
enum Aba { EQUIPAMENTOS, MELHORIAS, CONQUISTAS, PRESTIGIO, CARTEIRA }

const SAVE_PATH        := "user://savegame_v2.json"
const INTERVALO_SAVE   := 5.0
const FATOR_OFFLINE    := 0.5
const MAX_OFFLINE      := 43200.0  # 12 h
const MIN_OFFLINE      := 30.0

# ─── Estado do jogador ─────────────────────────────────────────────────────────
var dados              : float = 0.0
var dados_total        : float = 0.0
var mult_clique        : float = 1.0
var total_cliques      : int   = 0
var teraflops          : float = 0.0
var total_prestigos    : int   = 0
var mult_prestigio     : float = 1.0
var qtd_compra         : int   = 1
var timer_save         : float = 0.0
var offline_pendente   : float = 0.0

# ─── Dados do jogo ─────────────────────────────────────────────────────────────
var equipamentos       : Array[Equipamento] = []
var upgrades           : Array[Upgrade]     = []
var conquistas_ok      : Array              = []
var _conquistas_defs   : Array              = []
var _ups_count         : int = 0

# ─── Tab ───────────────────────────────────────────────────────────────────────
var _aba               : Aba  = Aba.EQUIPAMENTOS
var _btns_equip        : Array = []
var _btns_upgrades     : Array = []
var _lbl_prestigio     : Label
var _btn_prest_ok      : Button

# ─── Carteira ──────────────────────────────────────────────────────────────────
var _cart_lbl_saldo    : Label
var _cart_lbl_tokens   : Label
var _cart_lbl_conexao  : Label
var _cart_bar          : ProgressBar
var _cart_lbl_falta    : Label
var _cart_pix          : LineEdit
var _cart_btn_sacar    : Button
var _cart_btns         : Array = []   # [{btn, tarefa}]
var _ad_em_andamento   : bool  = false

# ─── @onready ──────────────────────────────────────────────────────────────────
@onready var lbl_dados   : Label  = $Layout/BarraTopo/VBoxBarraTopo/HBoxTopo/VBoxDados/LabelDados
@onready var lbl_dps     : Label  = $Layout/BarraTopo/VBoxBarraTopo/HBoxTopo/VBoxDados/LabelDPS
@onready var lbl_tf      : Label  = $Layout/BarraTopo/VBoxBarraTopo/HBoxTopo/VBoxTF/LabelTF
@onready var btn_prest   : Button = $Layout/BarraTopo/VBoxBarraTopo/HBoxTopo/VBoxTF/BotaoPrestigiar
@onready var btn_x1      : Button = $Layout/BarraTopo/VBoxBarraTopo/HBoxBotoes/BotaoX1
@onready var btn_x10     : Button = $Layout/BarraTopo/VBoxBarraTopo/HBoxBotoes/BotaoX10
@onready var btn_x100    : Button = $Layout/BarraTopo/VBoxBarraTopo/HBoxBotoes/BotaoX100
@onready var lbl_clique  : Label  = $Layout/BarraTopo/VBoxBarraTopo/HBoxBotoes/LabelClique
@onready var sala_visual : Control = $Layout/AreaVisual/SalaVisual
@onready var btn_gerar   : Button = $Layout/BotaoGerar
@onready var tab_equip   : Button = $Layout/BarraAbas/HBoxAbas/AbaEquip
@onready var tab_melh    : Button = $Layout/BarraAbas/HBoxAbas/AbaMelh
@onready var tab_conq    : Button = $Layout/BarraAbas/HBoxAbas/AbaConq
@onready var tab_prest   : Button = $Layout/BarraAbas/HBoxAbas/AbaPrest
@onready var tab_cart    : Button = $Layout/BarraAbas/HBoxAbas/AbaCart
@onready var container   : VBoxContainer = $Layout/PainelConteudo/ScrollConteudo/ContainerConteudo
@onready var popup_off   : AcceptDialog  = $PopupOffline
@onready var popup_conq  : AcceptDialog  = $PopupConquista


# ══════════════════════════════════════════════════════════════════════════════
#  INICIALIZAÇÃO
# ══════════════════════════════════════════════════════════════════════════════
func _ready() -> void:
	_criar_equipamentos()
	_criar_upgrades()
	_criar_conquistas()
	_conectar_sinais()
	carregar_jogo()
	_recalc_prestigio()
	_mudar_aba(Aba.EQUIPAMENTOS)
	sala_visual.atualizar(equipamentos)
	atualizar_ui()
	_conectar_backend()

	if offline_pendente > 0.0:
		popup_off.dialog_text = (
			"Seus servidores trabalharam enquanto voce estava fora!\n\n"
			+ "Ganho: " + Utils.formatar_numero(offline_pendente) + " dados"
		)
		popup_off.popup_centered()
		offline_pendente = 0.0


func _process(delta: float) -> void:
	var ganho := dps_total() * delta
	dados        += ganho
	dados_total  += ganho

	timer_save += delta
	if timer_save >= INTERVALO_SAVE:
		timer_save = 0.0
		salvar_jogo()

	atualizar_ui()
	_checar_conquistas()


func _conectar_sinais() -> void:
	btn_gerar.pressed.connect(_ao_clicar)
	btn_x1.pressed.connect(func():  _mudar_qtd(1))
	btn_x10.pressed.connect(func(): _mudar_qtd(10))
	btn_x100.pressed.connect(func(): _mudar_qtd(100))
	btn_prest.pressed.connect(func(): _mudar_aba(Aba.PRESTIGIO))
	tab_equip.pressed.connect(func(): _mudar_aba(Aba.EQUIPAMENTOS))
	tab_melh.pressed.connect(func():  _mudar_aba(Aba.MELHORIAS))
	tab_conq.pressed.connect(func():  _mudar_aba(Aba.CONQUISTAS))
	tab_prest.pressed.connect(func(): _mudar_aba(Aba.PRESTIGIO))
	tab_cart.pressed.connect(func():  _mudar_aba(Aba.CARTEIRA))
	AdService.ad_carregado.connect(_ao_carregar_ad)
	AdService.ad_recompensa.connect(_ao_recompensa_ad)
	AdService.ad_fechado.connect(_ao_fechar_ad)


# ══════════════════════════════════════════════════════════════════════════════
#  DEFINIÇÃO DOS DADOS
# ══════════════════════════════════════════════════════════════════════════════
func _criar_equipamentos() -> void:
	var lista: Array = [
		["Servidor",              10.0,          0.1  ],
		["Rack",                  120.0,          0.6  ],
		["Refrigeracao",          1_300.0,        3.0  ],
		["Gerador",               14_000.0,       20.0 ],
		["Sala de Servidores",    150_000.0,      120.0],
		["Andar Completo",        2_000_000.0,    600.0],
		["Data Center",           26_000_000.0,   3_200.0],
		["Mega Cluster",          350_000_000.0,  17_000.0],
		["Campus Digital",        4.7e9,          90_000.0],
		["Regiao Cloud",          6.5e10,         470_000.0],
		["Zona Disponibilidade",  8.8e11,         2_500_000.0],
		["Continente Digital",    1.2e13,         13_000_000.0],
		["Rede Global",           1.6e14,         70_000_000.0],
		["Satelites Orbitais",    2.1e15,         370_000_000.0],
		["DC Lunar",              2.9e16,         2_000_000_000.0],
		["Nuvem Interplanetaria", 4.0e17,         10_500_000_000.0],
		["Servidor Estelar",      5.5e18,         56_000_000_000.0],
		["Mega Inteligencia",     7.5e19,         280_000_000_000.0],
	]
	for item in lista:
		equipamentos.append(Equipamento.new(item[0], item[1], item[2]))


func _criar_upgrades() -> void:
	var reqs  : Array = [10,    25,     50,     100   ]
	var cmult : Array = [10.0,  100.0,  1000.0, 5000.0]
	for i in range(equipamentos.size()):
		var eq := equipamentos[i]
		for j in range(4):
			upgrades.append(Upgrade.new(
				"eq_%d_%d" % [i, j],
				"%s Lv.%d" % [eq.nome, j + 1],
				"x2 DPS de " + eq.nome,
				eq.custo_base * cmult[j],
				Upgrade.Tipo.MULTIPLICA_EQUIPAMENTO,
				i, 2.0, reqs[j]
			))

	var globais: Array = [
		["g_rede",   "Otimizacao de Rede",   "x1.5 todo DPS", 1e6,  1.5],
		["g_enrg",   "Energia Renovavel",    "x1.5 todo DPS", 5e7,  1.5],
		["g_fibr",   "Fibra Optica",         "x2 todo DPS",   1e9,  2.0],
		["g_resfr",  "Resfriamento Liquido", "x1.5 todo DPS", 5e10, 1.5],
		["g_ia1",    "IA de Gerenciamento",  "x2 todo DPS",   1e12, 2.0],
		["g_ia2",    "IA Quantica",          "x3 todo DPS",   1e15, 3.0],
		["g_cloud",  "Arquitetura Cloud",    "x2 todo DPS",   1e18, 2.0],
		["g_quant",  "Computacao Quantica",  "x3 todo DPS",   1e21, 3.0],
		["g_sing",   "Singularidade",        "x5 todo DPS",   1e25, 5.0],
	]
	for g in globais:
		upgrades.append(Upgrade.new(g[0], g[1], g[2], g[3],
			Upgrade.Tipo.MULTIPLICA_GLOBAL, -1, g[4], 0))

	var clicks: Array = [
		["c1","Teclado Mecanico",  "x2 click",  100.0,   2.0],
		["c2","Mouse Gamer",       "x2 click",  5_000.0, 2.0],
		["c3","Macro Script",      "x5 click",  5e4,     5.0],
		["c4","Auto-Clicker",      "x10 click", 1e7,     10.0],
		["c5","IA de Cliques",     "x25 click", 1e10,    25.0],
		["c6","Clique Quantico",   "x50 click", 1e14,    50.0],
	]
	for c in clicks:
		upgrades.append(Upgrade.new(c[0], c[1], c[2], c[3],
			Upgrade.Tipo.MULTIPLICA_CLIQUE, -1, c[4], 0))


func _criar_conquistas() -> void:
	_conquistas_defs = [
		{id="c_first",   nome="Primeiro Servidor!",    desc="Compre seu primeiro equipamento"},
		{id="c_1k",      nome="Cache Cheio",           desc="Acumule 1.000 dados"},
		{id="c_1m",      nome="Megabyte",              desc="Acumule 1 milhao de dados"},
		{id="c_1b",      nome="Gigabyte",              desc="Acumule 1 bilhao"},
		{id="c_1t",      nome="Terabyte",              desc="Acumule 1 trilhao"},
		{id="c_1qa",     nome="Petabyte",              desc="Acumule 1 quadrilhao"},
		{id="dps_100",   nome="Processando Rapido",    desc="Alcance 100 DPS"},
		{id="dps_10k",   nome="Pipeline de Dados",     desc="Alcance 10.000 DPS"},
		{id="dps_1m",    nome="Fluxo Continuo",        desc="Alcance 1M DPS"},
		{id="dps_1b",    nome="Supercomputador",       desc="Alcance 1B DPS"},
		{id="clk_100",   nome="Dedos Quentes",         desc="Clique 100 vezes"},
		{id="clk_1k",    nome="Maratonista",           desc="Clique 1.000 vezes"},
		{id="clk_10k",   nome="Lenda do Clique",       desc="Clique 10.000 vezes"},
		{id="eq_10",     nome="Mini Farm",             desc="Tenha 10 de qualquer equip"},
		{id="eq_50",     nome="Fazenda Digital",       desc="Tenha 50 de qualquer equip"},
		{id="eq_100",    nome="Grande Escala",         desc="Tenha 100 de qualquer equip"},
		{id="up_1",      nome="Otimizador",            desc="Compre 1 upgrade"},
		{id="up_10",     nome="Engenheiro",            desc="Compre 10 upgrades"},
		{id="up_25",     nome="Arquiteto",             desc="Compre 25 upgrades"},
		{id="prest_1",   nome="Renascimento",          desc="Faca seu primeiro prestigio"},
		{id="prest_5",   nome="Ciclo Eterno",          desc="Faca 5 prestigos"},
		{id="srvr_50",   nome="Fazenda de Servidores", desc="Tenha 50 Servidores"},
		{id="all_eq",    nome="Colecionador",          desc="Desbloqueie todos equipamentos"},
		{id="tf_10",     nome="Teraflop Veteran",      desc="Acumule 10 Teraflops"},
		{id="total_1t",  nome="Trilionario",           desc="Ganhe 1 trilhao no total"},
	]


# ══════════════════════════════════════════════════════════════════════════════
#  CÁLCULOS
# ══════════════════════════════════════════════════════════════════════════════
func dps_total() -> float:
	var t: float = 0.0
	for eq in equipamentos:
		t += eq.dps_total()
	return t * mult_prestigio * _mult_global()


func _mult_global() -> float:
	var m: float = 1.0
	for up in upgrades:
		if up.comprado and up.tipo == Upgrade.Tipo.MULTIPLICA_GLOBAL:
			m *= up.fator
	return m


func clique_total() -> float:
	return 1.0 * mult_clique * mult_prestigio


func _recalc_prestigio() -> void:
	mult_prestigio = 1.0 + teraflops * 0.02


func _tf_ganhaveis() -> float:
	return floor(sqrt(dados_total / 1e12))


func pode_prestigiar() -> bool:
	return dados_total >= 1e15


# ══════════════════════════════════════════════════════════════════════════════
#  AÇÕES DO JOGADOR
# ══════════════════════════════════════════════════════════════════════════════
func _ao_clicar() -> void:
	var g := clique_total()
	dados       += g
	dados_total += g
	total_cliques += 1


func _mudar_qtd(n: int) -> void:
	qtd_compra = n
	btn_x1.button_pressed   = (n == 1)
	btn_x10.button_pressed  = (n == 10)
	btn_x100.button_pressed = (n == 100)
	if _aba == Aba.EQUIPAMENTOS:
		_atualizar_btns_equip()


func _comprar_equip(eq: Equipamento) -> void:
	if not eq.pode_comprar(dados, qtd_compra):
		return
	dados -= eq.efetuar_compra(qtd_compra)
	sala_visual.atualizar(equipamentos)
	_rebuild_melhorias_se_necessario()


func _comprar_upgrade(up: Upgrade) -> void:
	if up.comprado or dados < up.custo:
		return
	dados -= up.custo
	up.comprado = true
	_aplicar_up(up)
	_ups_count += 1
	_mudar_aba(_aba)  # refresh tab


func _aplicar_up(up: Upgrade) -> void:
	match up.tipo:
		Upgrade.Tipo.MULTIPLICA_EQUIPAMENTO:
			if up.alvo >= 0 and up.alvo < equipamentos.size():
				equipamentos[up.alvo].multiplicador *= up.fator
		Upgrade.Tipo.MULTIPLICA_CLIQUE:
			mult_clique *= up.fator
		Upgrade.Tipo.MULTIPLICA_GLOBAL:
			pass  # calculado em _mult_global()


func _confirmar_prestigio() -> void:
	if not pode_prestigiar():
		return
	teraflops     += _tf_ganhaveis()
	total_prestigos += 1
	dados          = 0.0
	dados_total    = 0.0
	total_cliques  = 0
	mult_clique    = 1.0
	_ups_count     = 0
	for eq in equipamentos:
		eq.quantidade   = 0
		eq.custo_atual  = eq.custo_base
		eq.multiplicador = 1.0
	for up in upgrades:
		up.comprado = false
	_recalc_prestigio()
	sala_visual.atualizar(equipamentos)
	_mudar_aba(Aba.EQUIPAMENTOS)


# ══════════════════════════════════════════════════════════════════════════════
#  SISTEMA DE ABAS
# ══════════════════════════════════════════════════════════════════════════════
func _mudar_aba(nova: Aba) -> void:
	_aba = nova
	tab_equip.button_pressed = (nova == Aba.EQUIPAMENTOS)
	tab_melh.button_pressed  = (nova == Aba.MELHORIAS)
	tab_conq.button_pressed  = (nova == Aba.CONQUISTAS)
	tab_prest.button_pressed = (nova == Aba.PRESTIGIO)
	tab_cart.button_pressed  = (nova == Aba.CARTEIRA)
	_btns_equip.clear()
	_btns_upgrades.clear()
	_lbl_prestigio    = null
	_btn_prest_ok     = null
	_cart_lbl_saldo   = null
	_cart_lbl_tokens  = null
	_cart_lbl_conexao = null
	_cart_bar         = null
	_cart_lbl_falta   = null
	_cart_pix         = null
	_cart_btn_sacar   = null
	_cart_btns.clear()
	_limpar_container()

	match nova:
		Aba.EQUIPAMENTOS: _popular_equipamentos()
		Aba.MELHORIAS:    _popular_melhorias()
		Aba.CONQUISTAS:   _popular_conquistas()
		Aba.PRESTIGIO:    _popular_prestigio()
		Aba.CARTEIRA:     _popular_carteira()


func _limpar_container() -> void:
	for c in container.get_children():
		c.queue_free()


func _popular_equipamentos() -> void:
	for eq in equipamentos:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 12)
		btn.custom_minimum_size = Vector2(0, 52)
		btn.pressed.connect(_comprar_equip.bind(eq))
		_btns_equip.append(btn)
		container.add_child(btn)
	_atualizar_btns_equip()


func _atualizar_btns_equip() -> void:
	for i in range(min(_btns_equip.size(), equipamentos.size())):
		var eq  : Equipamento = equipamentos[i]
		var btn : Button      = _btns_equip[i]
		var custo := eq.custo_compra(qtd_compra)
		var suf   := ("" if qtd_compra == 1 else " (x%d)" % qtd_compra)
		btn.text = "%s  [%d]\n  %s%s    DPS: %s/s" % [
			eq.nome, eq.quantidade,
			Utils.formatar_numero(custo), suf,
			Utils.formatar_numero(eq.dps_total())
		]
		btn.disabled = dados < custo


func _popular_melhorias() -> void:
	var algum := false
	for up in upgrades:
		if not up.esta_disponivel(equipamentos):
			continue
		algum = true
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		btn.custom_minimum_size = Vector2(0, 46)
		btn.text = "%s\n  %s   [%s]" % [up.nome, up.descricao,
			Utils.formatar_numero(up.custo)]
		btn.disabled = dados < up.custo
		btn.set_meta("up_id", up.id)
		btn.pressed.connect(_comprar_upgrade.bind(up))
		_btns_upgrades.append(btn)
		container.add_child(btn)

	if not algum:
		var lbl := Label.new()
		lbl.text = "Nenhuma melhoria disponivel.\nCompre mais equipamentos!"
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_color_override("font_color", Color(0.42, 0.42, 0.52))
		container.add_child(lbl)


func _rebuild_melhorias_se_necessario() -> void:
	if _aba == Aba.MELHORIAS:
		_mudar_aba(Aba.MELHORIAS)


func _popular_conquistas() -> void:
	var ok_count := conquistas_ok.size()
	var lbl_prog := Label.new()
	lbl_prog.text = "Conquistas: %d / %d" % [ok_count, _conquistas_defs.size()]
	lbl_prog.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prog.add_theme_color_override("font_color", Color(0.6, 0.9, 0.6))
	container.add_child(lbl_prog)
	container.add_child(HSeparator.new())

	for c in _conquistas_defs:
		var ok : bool = c.id in conquistas_ok
		var lbl := Label.new()
		lbl.text = "%s %s\n    %s" % [("[OK]" if ok else "[ ]"), c.nome, c.desc]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color",
			Color(0.3, 1.0, 0.48) if ok else Color(0.4, 0.4, 0.5))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		container.add_child(lbl)
		container.add_child(HSeparator.new())


func _popular_prestigio() -> void:
	_lbl_prestigio = Label.new()
	_lbl_prestigio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_prestigio.add_theme_color_override("font_color", Color(0.9, 0.86, 0.58))
	_lbl_prestigio.add_theme_font_size_override("font_size", 13)
	_lbl_prestigio.text = _texto_prestigio()
	container.add_child(_lbl_prestigio)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 16)
	container.add_child(spacer)

	_btn_prest_ok = Button.new()
	_btn_prest_ok.text = "CONFIRMAR PRESTIGIO"
	_btn_prest_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_prest_ok.custom_minimum_size = Vector2(0, 55)
	_btn_prest_ok.disabled = not pode_prestigiar()
	_btn_prest_ok.pressed.connect(_confirmar_prestigio)
	container.add_child(_btn_prest_ok)


func _texto_prestigio() -> String:
	if not pode_prestigiar():
		return (
			"Requisito: 1 Quadrilhao de dados ganhos no total.\n\n"
			+ "Total ganho: " + Utils.formatar_numero(dados_total) + "\n"
			+ "Faltam: " + Utils.formatar_numero(1e15 - dados_total) + "\n\n"
			+ "Cada Teraflop = +2%% a todo DPS e cliques."
		)
	var tf := _tf_ganhaveis()
	return (
		"Voce pode prestigiar!\n\n"
		+ "Teraflops a ganhar: +" + str(int(tf)) + "\n"
		+ "Total apos: " + str(int(teraflops + tf)) + " TF\n"
		+ "Bonus total: +%.0f%%\n\n" % [(teraflops + tf) * 2.0]
		+ "ATENCAO: Voce perdera todos os dados e equipamentos!"
	)


# ══════════════════════════════════════════════════════════════════════════════
#  CARTEIRA  (tokens reais — desacoplada do saldo do jogo)
# ══════════════════════════════════════════════════════════════════════════════
func _popular_carteira() -> void:
	# ── Saldo em destaque ──────────────────────────────────────────────────
	_cart_lbl_saldo = Label.new()
	_cart_lbl_saldo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cart_lbl_saldo.add_theme_font_size_override("font_size", 34)
	_cart_lbl_saldo.add_theme_color_override("font_color", Color(0.18, 0.95, 0.45))
	container.add_child(_cart_lbl_saldo)

	_cart_lbl_tokens = Label.new()
	_cart_lbl_tokens.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cart_lbl_tokens.add_theme_font_size_override("font_size", 11)
	_cart_lbl_tokens.add_theme_color_override("font_color", Color(0.6, 0.65, 0.78))
	container.add_child(_cart_lbl_tokens)

	_cart_lbl_conexao = Label.new()
	_cart_lbl_conexao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cart_lbl_conexao.add_theme_font_size_override("font_size", 10)
	container.add_child(_cart_lbl_conexao)

	# ── Progresso até o saque ──────────────────────────────────────────────
	_cart_bar = ProgressBar.new()
	_cart_bar.min_value = 0
	_cart_bar.max_value = Carteira.SAQUE_MINIMO_TOKENS
	_cart_bar.show_percentage = false
	_cart_bar.custom_minimum_size = Vector2(0, 14)
	container.add_child(_cart_bar)

	_cart_lbl_falta = Label.new()
	_cart_lbl_falta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cart_lbl_falta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cart_lbl_falta.add_theme_font_size_override("font_size", 11)
	_cart_lbl_falta.add_theme_color_override("font_color", Color(0.72, 0.72, 0.82))
	container.add_child(_cart_lbl_falta)

	container.add_child(HSeparator.new())

	# ── Tarefas (ganhar tokens) ────────────────────────────────────────────
	container.add_child(_titulo_secao("GANHAR TOKENS"))
	for t in Tarefas.LISTA:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 50)
		btn.add_theme_font_size_override("font_size", 12)
		btn.pressed.connect(_tarefa_pressionada.bind(t))
		_cart_btns.append({"btn": btn, "tarefa": t})
		container.add_child(btn)

	container.add_child(HSeparator.new())

	# ── Saque PIX ──────────────────────────────────────────────────────────
	container.add_child(_titulo_secao("SACAR VIA PIX"))
	_cart_pix = LineEdit.new()
	_cart_pix.placeholder_text = "Sua chave PIX (CPF, email, telefone)"
	_cart_pix.text = Carteira.chave_pix
	_cart_pix.add_theme_font_size_override("font_size", 12)
	container.add_child(_cart_pix)

	_cart_btn_sacar = Button.new()
	_cart_btn_sacar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_btn_sacar.custom_minimum_size = Vector2(0, 48)
	_cart_btn_sacar.add_theme_font_size_override("font_size", 15)
	_cart_btn_sacar.pressed.connect(_ao_sacar)
	container.add_child(_cart_btn_sacar)

	# ── Histórico de saques ────────────────────────────────────────────────
	if not Carteira.saques.is_empty():
		container.add_child(HSeparator.new())
		container.add_child(_titulo_secao("MEUS SAQUES"))
		for s in Carteira.saques:
			var lbl := Label.new()
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.62))
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.text = "%s  ->  %s   [%s]" % [
				Carteira.formatar_reais(s.get("valor_reais", 0.0)),
				str(s.get("chave", s.get("pix_key", ""))),
				str(s.get("status", "pendente"))]
			container.add_child(lbl)

	_atualizar_carteira_ui()
	_atualizar_btns_tarefa()


func _titulo_secao(txt: String) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	return lbl


func _atualizar_carteira_ui() -> void:
	if is_instance_valid(_cart_lbl_saldo):
		_cart_lbl_saldo.text = Carteira.formatar_reais(Carteira.saldo_reais())
	if is_instance_valid(_cart_lbl_tokens):
		_cart_lbl_tokens.text = "%s tokens   (100 tokens = R$ 0,01)" % _milhar(Carteira.tokens)
	if is_instance_valid(_cart_lbl_conexao):
		if API.online:
			_cart_lbl_conexao.text = "● Online (saldo no servidor)"
			_cart_lbl_conexao.add_theme_color_override("font_color", Color(0.3, 0.85, 0.4))
		else:
			_cart_lbl_conexao.text = "● Offline (saldo local — sem backend)"
			_cart_lbl_conexao.add_theme_color_override("font_color", Color(0.7, 0.55, 0.3))
	if is_instance_valid(_cart_bar):
		_cart_bar.value = min(Carteira.tokens, Carteira.SAQUE_MINIMO_TOKENS)
	if is_instance_valid(_cart_lbl_falta):
		if Carteira.tokens >= Carteira.SAQUE_MINIMO_TOKENS:
			_cart_lbl_falta.text = "Voce ja pode sacar!"
		else:
			_cart_lbl_falta.text = "Faltam %s para o saque minimo de %s" % [
				Carteira.formatar_reais(Carteira.tokens_para_reais(Carteira.falta_para_saque())),
				Carteira.formatar_reais(Carteira.tokens_para_reais(Carteira.SAQUE_MINIMO_TOKENS))]
	if is_instance_valid(_cart_btn_sacar):
		var pode := Carteira.tokens >= Carteira.SAQUE_MINIMO_TOKENS
		_cart_btn_sacar.disabled = not pode
		_cart_btn_sacar.text = ("SACAR %s" % Carteira.formatar_reais(Carteira.saldo_reais())) \
			if pode else "SAQUE A PARTIR DE R$ 10,00"


func _atualizar_btns_tarefa() -> void:
	for item in _cart_btns:
		var btn: Button = item["btn"]
		var t: Dictionary = item["tarefa"]
		if not is_instance_valid(btn):
			continue
		if t.get("tipo", "") == "ad":
			var usos := Carteira.usos_hoje(t.id)
			var limite := int(t.limite)
			if _ad_em_andamento:
				btn.text = "%s\n  Carregando anuncio..." % t.nome
				btn.disabled = true
			elif usos >= limite:
				btn.text = "%s\n  Limite diario atingido (volte amanha)" % t.nome
				btn.disabled = true
			else:
				btn.text = "%s\n  +%d tokens (%s)    %d/%d hoje" % [
					t.nome, int(t.tokens),
					Carteira.formatar_reais(Carteira.tokens_para_reais(int(t.tokens))),
					usos, limite]
				btn.disabled = false
		else:
			btn.text = "%s\n  %s" % [t.nome, t.desc]
			btn.disabled = _ad_em_andamento


func _tarefa_pressionada(t: Dictionary) -> void:
	match t.get("tipo", ""):
		"ad":
			if _ad_em_andamento:
				return
			if Carteira.usos_hoje(t.id) >= int(t.limite):
				return
			AdService.mostrar_rewarded(t.id)
		_:
			popup_conq.title = "Em breve"
			popup_conq.dialog_text = str(t.get("nome", "")) + "\n\nIntegracao em desenvolvimento."
			popup_conq.popup_centered()


func _ao_carregar_ad() -> void:
	_ad_em_andamento = true
	if _aba == Aba.CARTEIRA:
		_atualizar_btns_tarefa()


func _ao_recompensa_ad(origem: String) -> void:
	var t := Tarefas.por_id(origem)
	if t.is_empty():
		return
	var creditado := int(t.tokens)

	if API.online:
		if AdService.usando_real():
			# AdMob real: o Google chama nosso SSV e o SERVIDOR credita.
			# O cliente so espera um instante e re-sincroniza o saldo.
			await get_tree().create_timer(2.0).timeout
			await _sincronizar_carteira()
			Carteira.registrar_uso(origem)
		else:
			# Stub/dev: cliente pede o credito ao endpoint de teste.
			var reward_id := API.gerar_uuid()
			var r = await API.creditar_ad(origem, reward_id)
			if r.ok and r.data != null:
				Carteira.aplicar_credito_remoto(int(r.data.get("tokens", Carteira.tokens)), creditado)
				Carteira.registrar_uso(origem)
			else:
				var msg := "Nao foi possivel creditar agora."
				if r.data != null:
					msg = str(r.data.get("detail", msg))
				popup_conq.title       = "Ops"
				popup_conq.dialog_text = msg
				popup_conq.popup_centered()
				return
	else:
		# Offline: credita local (modo de teste sem backend).
		Carteira.creditar(creditado, str(t.get("nome", "Anuncio")))
		Carteira.registrar_uso(origem)

	popup_conq.title       = "Tokens recebidos!"
	popup_conq.dialog_text = "+%d tokens  (%s)\n\nNovo saldo: %s" % [
		creditado,
		Carteira.formatar_reais(Carteira.tokens_para_reais(creditado)),
		Carteira.formatar_reais(Carteira.saldo_reais())]
	popup_conq.popup_centered()


func _ao_fechar_ad() -> void:
	_ad_em_andamento = false
	if _aba == Aba.CARTEIRA:
		_mudar_aba(Aba.CARTEIRA)  # rebuild para refletir saldo/limite


func _ao_sacar() -> void:
	var chave := _cart_pix.text.strip_edges() if is_instance_valid(_cart_pix) else ""
	if chave == "":
		popup_conq.title       = "Chave PIX obrigatoria"
		popup_conq.dialog_text = "Informe sua chave PIX para poder sacar."
		popup_conq.popup_centered()
		return
	Carteira.definir_chave_pix(chave)

	if API.online:
		var r = await API.criar_saque(chave)
		if r.ok and r.data != null:
			var valor := float(r.data.get("valor_reais", 0.0))
			await _sincronizar_carteira()
			popup_conq.title       = "Saque solicitado!"
			popup_conq.dialog_text = "Pedido de %s enviado.\nCai em ate 24h na chave:\n%s" % [
				Carteira.formatar_reais(valor), chave]
			popup_conq.popup_centered()
			_mudar_aba(Aba.CARTEIRA)
		else:
			var msg := "Nao foi possivel sacar agora."
			if r.data != null:
				msg = str(r.data.get("detail", msg))
			popup_conq.title       = "Saque nao realizado"
			popup_conq.dialog_text = msg
			popup_conq.popup_centered()
		return

	# Offline: fluxo local.
	if not Carteira.pode_sacar():
		return
	var valor_local := Carteira.saldo_reais()
	if Carteira.solicitar_saque():
		popup_conq.title       = "Saque solicitado!"
		popup_conq.dialog_text = "Pedido de %s enviado.\nCai em ate 24h na chave:\n%s" % [
			Carteira.formatar_reais(valor_local), chave]
		popup_conq.popup_centered()
		_mudar_aba(Aba.CARTEIRA)


func _conectar_backend() -> void:
	if await API.login_device():
		await _sincronizar_carteira()
		if _aba == Aba.CARTEIRA:
			_mudar_aba(Aba.CARTEIRA)


func _sincronizar_carteira() -> void:
	var r = await API.get_carteira()
	if r.ok and r.data != null:
		Carteira.definir_do_servidor(r.data)
	var s = await API.listar_saques()
	if s.ok and s.data is Array:
		Carteira.saques = s.data


# Formata inteiro com separador de milhar: 100000 -> "100.000"
func _milhar(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "." + out
	return ("-" if n < 0 else "") + out


# ══════════════════════════════════════════════════════════════════════════════
#  ATUALIZAÇÃO DA UI (chamada todo frame)
# ══════════════════════════════════════════════════════════════════════════════
func atualizar_ui() -> void:
	lbl_dados.text  = "Dados: " + Utils.formatar_numero(dados)
	lbl_dps.text    = ("DPS: " + Utils.formatar_numero(dps_total())
		+ "/s  |  Total: " + Utils.formatar_numero(dados_total))
	lbl_tf.text     = "TF: %d  (+%.0f%%)" % [int(teraflops), (mult_prestigio - 1.0) * 100.0]
	lbl_clique.text = "+" + Utils.formatar_numero(clique_total()) + "/clique"
	btn_prest.disabled = not pode_prestigiar()

	match _aba:
		Aba.EQUIPAMENTOS:
			_atualizar_btns_equip()
		Aba.MELHORIAS:
			for btn in _btns_upgrades:
				if not is_instance_valid(btn):
					continue
				var uid: String = btn.get_meta("up_id", "")
				for up in upgrades:
					if up.id == uid:
						btn.disabled = dados < up.custo
						break
		Aba.PRESTIGIO:
			if is_instance_valid(_lbl_prestigio):
				_lbl_prestigio.text = _texto_prestigio()
			if is_instance_valid(_btn_prest_ok):
				_btn_prest_ok.disabled = not pode_prestigiar()
		Aba.CARTEIRA:
			_atualizar_carteira_ui()


# ══════════════════════════════════════════════════════════════════════════════
#  CONQUISTAS
# ══════════════════════════════════════════════════════════════════════════════
func _checar_conquistas() -> void:
	var dps := dps_total()
	var any10 := false; var any50 := false; var any100 := false
	var all   := true
	for eq in equipamentos:
		if eq.quantidade == 0: all = false
		if eq.quantidade >= 10:  any10  = true
		if eq.quantidade >= 50:  any50  = true
		if eq.quantidade >= 100: any100 = true

	var checks := {
		"c_first":  equipamentos.any(func(e): return e.quantidade > 0),
		"c_1k":     dados >= 1_000.0,
		"c_1m":     dados >= 1_000_000.0,
		"c_1b":     dados >= 1e9,
		"c_1t":     dados >= 1e12,
		"c_1qa":    dados >= 1e15,
		"dps_100":  dps >= 100.0,
		"dps_10k":  dps >= 10_000.0,
		"dps_1m":   dps >= 1_000_000.0,
		"dps_1b":   dps >= 1_000_000_000.0,
		"clk_100":  total_cliques >= 100,
		"clk_1k":   total_cliques >= 1_000,
		"clk_10k":  total_cliques >= 10_000,
		"eq_10":    any10,  "eq_50": any50,  "eq_100": any100,
		"up_1":     _ups_count >= 1,
		"up_10":    _ups_count >= 10,
		"up_25":    _ups_count >= 25,
		"prest_1":  total_prestigos >= 1,
		"prest_5":  total_prestigos >= 5,
		"srvr_50":  equipamentos[0].quantidade >= 50,
		"all_eq":   all,
		"tf_10":    teraflops >= 10.0,
		"total_1t": dados_total >= 1e12,
	}

	var novo := false
	for c_id in checks:
		if checks[c_id] and c_id not in conquistas_ok:
			conquistas_ok.append(c_id)
			_mostrar_conquista(c_id)
			novo = true
	if novo and _aba == Aba.CONQUISTAS:
		_mudar_aba(Aba.CONQUISTAS)


func _mostrar_conquista(c_id: String) -> void:
	for c in _conquistas_defs:
		if c.id == c_id:
			popup_conq.title       = "Conquista Desbloqueada!"
			popup_conq.dialog_text = c.nome + "\n" + c.desc
			popup_conq.popup_centered()
			return


# ══════════════════════════════════════════════════════════════════════════════
#  SAVE / LOAD
# ══════════════════════════════════════════════════════════════════════════════
func salvar_jogo() -> void:
	var data := {
		"dados": dados, "dados_total": dados_total,
		"mult_clique": mult_clique, "total_cliques": total_cliques,
		"teraflops": teraflops, "total_prestigos": total_prestigos,
		"ups_count": _ups_count, "conquistas": conquistas_ok,
		"equipamentos": [], "upgrades": [],
		"timestamp": Time.get_unix_time_from_system()
	}
	for eq in equipamentos: data["equipamentos"].append(eq.para_dicionario())
	for up in upgrades:     data["upgrades"].append(up.para_dicionario())

	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()


func carregar_jogo() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f: return
	var txt := f.get_as_text()
	f.close()

	var d = JSON.parse_string(txt)
	if d == null: return

	dados          = d.get("dados",          0.0)
	dados_total    = d.get("dados_total",    dados)
	mult_clique    = d.get("mult_clique",    1.0)
	total_cliques  = d.get("total_cliques",  0)
	teraflops      = d.get("teraflops",      0.0)
	total_prestigos = d.get("total_prestigos", 0)
	_ups_count     = d.get("ups_count",      0)
	conquistas_ok  = d.get("conquistas",     [])

	var eqs: Array = d.get("equipamentos", [])
	for i in range(min(eqs.size(), equipamentos.size())):
		equipamentos[i].carregar_de_dicionario(eqs[i])

	var ups: Array = d.get("upgrades", [])
	for su in ups:
		if su.get("comprado", false):
			for up in upgrades:
				if up.id == su.get("id", ""):
					up.comprado = true
					_aplicar_up(up)
					break

	# Bonus offline
	var ts: float = d.get("timestamp", 0.0)
	if ts > 0.0:
		var secs: float = min(Time.get_unix_time_from_system() - ts, MAX_OFFLINE)
		if secs >= MIN_OFFLINE:
			var g := dps_total() * secs * FATOR_OFFLINE
			dados       += g
			dados_total += g
			offline_pendente = g


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		salvar_jogo()
		get_tree().quit()
