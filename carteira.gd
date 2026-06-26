extends Node
## ══════════════════════════════════════════════════════════════════════════
##  CARTEIRA  —  sistema de tokens proprios, 100% desacoplado do saldo do jogo.
##  O saldo do jogo ("dados") e so retencao; AQUI fica o dinheiro real.
##
##  Cambio:  1 centavo (R$ 0,01) = 100 tokens
##           => R$ 1,00  = 10.000 tokens
##           => saque min R$ 10,00 = 100.000 tokens
##
##  Autoload (singleton global). Persiste em arquivo proprio.
## ══════════════════════════════════════════════════════════════════════════

signal saldo_alterado(novo_saldo: int)
signal saque_solicitado(valor_reais: float)
signal transacao_registrada(tx: Dictionary)

const TOKENS_POR_CENTAVO  := 100
const TOKENS_POR_REAL     := 10000     # 100 centavos * 100 tokens
const SAQUE_MINIMO_TOKENS := 100000    # R$ 10,00
const SAVE_PATH           := "user://carteira_v1.json"
const MAX_HISTORICO       := 100

# ─── Estado ────────────────────────────────────────────────────────────────
var online       : bool   = false  # true quando o saldo veio do servidor
var tokens       : int    = 0
var total_ganho  : int    = 0    # total ja creditado (lifetime)
var total_sacado : int    = 0    # total em tokens ja sacado (lifetime)
var chave_pix    : String = ""
var historico    : Array  = []   # [{tipo, origem, tokens, ts}]
var saques       : Array  = []   # [{valor_reais, tokens, chave, status, ts}]

# Controle de limite diario por tarefa
var _dia      : String     = ""
var _contagem : Dictionary = {}  # {tarefa_id: usos_hoje}


func _ready() -> void:
	carregar()


# ─── Conversao ──────────────────────────────────────────────────────────────
func tokens_para_reais(t: int) -> float:
	return float(t) / float(TOKENS_POR_REAL)


func reais_para_tokens(r: float) -> int:
	return int(round(r * float(TOKENS_POR_REAL)))


func saldo_reais() -> float:
	return tokens_para_reais(tokens)


func formatar_reais(r: float) -> String:
	return ("R$ %.2f" % r).replace(".", ",")


# ─── Sincronizacao com o servidor (autoridade) ──────────────────────────────
func definir_do_servidor(d: Dictionary) -> void:
	tokens       = int(d.get("tokens", tokens))
	total_ganho  = int(d.get("total_ganho", total_ganho))
	total_sacado = int(d.get("total_sacado", total_sacado))
	var pk := str(d.get("pix_key", ""))
	if pk != "":
		chave_pix = pk
	online = true
	saldo_alterado.emit(tokens)
	salvar()


# Aplica um credito ja confirmado pelo servidor (novo saldo absoluto).
func aplicar_credito_remoto(novo_saldo: int, creditado: int) -> void:
	tokens       = novo_saldo
	total_ganho += creditado
	_registrar("credito", "servidor", creditado)
	saldo_alterado.emit(tokens)
	salvar()


# ─── Credito ────────────────────────────────────────────────────────────────
func creditar(qtd_tokens: int, origem: String) -> void:
	if qtd_tokens <= 0:
		return
	tokens      += qtd_tokens
	total_ganho += qtd_tokens
	_registrar("credito", origem, qtd_tokens)
	saldo_alterado.emit(tokens)
	salvar()


# ─── Saque ──────────────────────────────────────────────────────────────────
func pode_sacar() -> bool:
	return tokens >= SAQUE_MINIMO_TOKENS and chave_pix != ""


func falta_para_saque() -> int:
	return max(0, SAQUE_MINIMO_TOKENS - tokens)


func definir_chave_pix(chave: String) -> void:
	chave_pix = chave.strip_edges()
	salvar()


func solicitar_saque() -> bool:
	if not pode_sacar():
		return false
	var qtd   := tokens
	var valor := saldo_reais()
	var saque := {
		"valor_reais": valor,
		"tokens":      qtd,
		"chave":       chave_pix,
		"status":      "pendente",   # pendente -> processando -> pago / recusado
		"ts":          Time.get_unix_time_from_system(),
	}
	saques.push_front(saque)
	tokens        = 0
	total_sacado += qtd
	_registrar("saque", "PIX", -qtd)
	saldo_alterado.emit(tokens)
	saque_solicitado.emit(valor)
	salvar()
	# TODO backend: POST /v1/saques  ->  fila + Celcoin (PIX). Aqui so registra local.
	return true


# ─── Limite diario de tarefas ───────────────────────────────────────────────
func _hoje() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d" % [dt.year, dt.month, dt.day]


func _checar_dia() -> void:
	var h := _hoje()
	if h != _dia:
		_dia = h
		_contagem = {}


func usos_hoje(tarefa_id: String) -> int:
	_checar_dia()
	return int(_contagem.get(tarefa_id, 0))


func registrar_uso(tarefa_id: String) -> void:
	_checar_dia()
	_contagem[tarefa_id] = usos_hoje(tarefa_id) + 1
	salvar()


# ─── Historico ──────────────────────────────────────────────────────────────
func _registrar(tipo: String, origem: String, delta: int) -> void:
	var tx := {
		"tipo":   tipo,
		"origem": origem,
		"tokens": delta,
		"ts":     Time.get_unix_time_from_system(),
	}
	historico.push_front(tx)
	if historico.size() > MAX_HISTORICO:
		historico.resize(MAX_HISTORICO)
	transacao_registrada.emit(tx)


# ─── Persistencia ───────────────────────────────────────────────────────────
func salvar() -> void:
	var data := {
		"tokens":       tokens,
		"total_ganho":  total_ganho,
		"total_sacado": total_sacado,
		"chave_pix":    chave_pix,
		"historico":    historico,
		"saques":       saques,
		"dia":          _dia,
		"contagem":     _contagem,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))
		f.close()


func carregar() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if d == null:
		return
	tokens       = int(d.get("tokens", 0))
	total_ganho  = int(d.get("total_ganho", 0))
	total_sacado = int(d.get("total_sacado", 0))
	chave_pix    = d.get("chave_pix", "")
	historico    = d.get("historico", [])
	saques       = d.get("saques", [])
	_dia         = d.get("dia", "")
	_contagem    = d.get("contagem", {})
