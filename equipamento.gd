class_name Equipamento
extends RefCounted

var nome: String
var quantidade: int = 0
var custo_base: float
var custo_atual: float
var dps: float
var fator_crescimento: float = 1.15
var multiplicador: float = 1.0


func _init(p_nome: String, p_custo_base: float, p_dps: float) -> void:
	nome = p_nome
	custo_base = p_custo_base
	custo_atual = p_custo_base
	dps = p_dps


func pode_comprar(dados_disponiveis: float, n: int = 1) -> bool:
	return dados_disponiveis >= custo_compra(n)


# Custo total de comprar N unidades (soma geométrica)
func custo_compra(n: int) -> float:
	if n <= 1:
		return custo_atual
	return custo_atual * (pow(fator_crescimento, n) - 1.0) / (fator_crescimento - 1.0)


func efetuar_compra(n: int = 1) -> float:
	var custo_pago: float = custo_compra(n)
	quantidade += n
	custo_atual *= pow(fator_crescimento, n)
	return custo_pago


func dps_total() -> float:
	return dps * quantidade * multiplicador


func para_dicionario() -> Dictionary:
	return {
		"quantidade": quantidade,
		"custo_atual": custo_atual,
		"multiplicador": multiplicador
	}


func carregar_de_dicionario(dados_salvos: Dictionary) -> void:
	quantidade = dados_salvos.get("quantidade", 0)
	custo_atual = dados_salvos.get("custo_atual", custo_base)
	multiplicador = dados_salvos.get("multiplicador", 1.0)
