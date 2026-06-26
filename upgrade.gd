class_name Upgrade
extends RefCounted

enum Tipo {
	MULTIPLICA_EQUIPAMENTO,
	MULTIPLICA_GLOBAL,
	MULTIPLICA_CLIQUE,
}

var id: String
var nome: String
var descricao: String
var custo: float
var tipo: Tipo
var alvo: int = -1
var fator: float = 2.0
var comprado: bool = false
var requisito_quantidade: int = 0


func _init(p_id: String, p_nome: String, p_desc: String, p_custo: float,
		p_tipo: Tipo, p_alvo: int, p_fator: float, p_req: int = 0) -> void:
	id = p_id
	nome = p_nome
	descricao = p_desc
	custo = p_custo
	tipo = p_tipo
	alvo = p_alvo
	fator = p_fator
	requisito_quantidade = p_req


func esta_disponivel(equipamentos: Array) -> bool:
	if comprado:
		return false
	if requisito_quantidade > 0 and alvo >= 0 and alvo < equipamentos.size():
		return equipamentos[alvo].quantidade >= requisito_quantidade
	return true


func para_dicionario() -> Dictionary:
	return {"id": id, "comprado": comprado}


func carregar_de_dicionario(dados_salvos: Dictionary) -> void:
	comprado = dados_salvos.get("comprado", false)
