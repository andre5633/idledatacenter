extends Node
## ══════════════════════════════════════════════════════════════════════════
##  API  —  cliente HTTP do backend da Carteira (autoridade do saldo).
##
##  Servidor DECIDE, cliente EXIBE. Se o backend nao responder, a Carteira
##  cai no modo local (offline) e segue funcionando para testes.
##
##  Autoload (singleton global).
## ══════════════════════════════════════════════════════════════════════════

signal estado_conexao(online: bool)

## URL do backend.
##   - Producao (VPS) ............. https://carteira.projetosninja.online
##   - Local no PC (sem VPS) ...... http://127.0.0.1:8000
## Em producao deixamos o dominio: o celular precisa alcancar pela internet
## e e o mesmo host onde o AdMob manda o callback SSV.
const BASE_URL := "https://carteira.projetosninja.online"
const TIMEOUT  := 10.0

var token     : String = ""
var device_id : String = ""
var user_id   : int    = 0
var online    : bool   = false


func _ready() -> void:
	device_id = _obter_device_id()


# ─── Identidade do dispositivo ──────────────────────────────────────────────
func _obter_device_id() -> String:
	var path := "user://device_id.txt"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			var id := f.get_as_text().strip_edges()
			f.close()
			if id != "":
				return id
	var novo := gerar_uuid()
	var fw := FileAccess.open(path, FileAccess.WRITE)
	if fw:
		fw.store_string(novo)
		fw.close()
	return novo


func gerar_uuid() -> String:
	const HEX := "0123456789abcdef"
	var s := ""
	for i in range(32):
		s += HEX[randi() % 16]
	return s


# ─── Requisicao base ────────────────────────────────────────────────────────
# Retorna: {ok: bool, code: int, data: Variant}
func _req(metodo: int, path: String, corpo, autenticar: bool = true) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	add_child(http)

	var headers := PackedStringArray(["Content-Type: application/json"])
	if autenticar and token != "":
		headers.append("Authorization: Bearer " + token)

	var body_txt := ""
	if corpo != null:
		body_txt = JSON.stringify(corpo)

	var err := http.request(BASE_URL + path, headers, metodo, body_txt)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": null}

	var res = await http.request_completed
	http.queue_free()

	var code: int = res[1]
	var txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(txt) if txt != "" else null
	return {"ok": code >= 200 and code < 300, "code": code, "data": data}


# ─── Endpoints ──────────────────────────────────────────────────────────────
func login_device() -> bool:
	var r = await _req(HTTPClient.METHOD_POST, "/v1/auth/device",
		{"device_id": device_id}, false)
	online = r.ok and r.data != null
	if online:
		token = str(r.data.get("access_token", ""))
		user_id = int(r.data.get("user_id", 0))
	estado_conexao.emit(online)
	return online


func get_carteira() -> Dictionary:
	return await _req(HTTPClient.METHOD_GET, "/v1/carteira", null)


func creditar_ad(task_id: String, reward_id: String) -> Dictionary:
	return await _req(HTTPClient.METHOD_POST, "/v1/tarefas/ad/recompensa",
		{"task_id": task_id, "reward_id": reward_id})


func criar_saque(pix_key: String) -> Dictionary:
	return await _req(HTTPClient.METHOD_POST, "/v1/saques", {"pix_key": pix_key})


func listar_saques() -> Dictionary:
	return await _req(HTTPClient.METHOD_GET, "/v1/saques", null)
