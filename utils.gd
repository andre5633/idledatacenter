class_name Utils
extends RefCounted

# Sufixos pra números grandes (cada um é 1000x maior que o anterior)
const SUFIXOS = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


# Formata um número grande de forma legível
# Exemplos:
#   42       → "42"
#   1234     → "1.23K"
#   1500000  → "1.50M"
#   9.5e15   → "9.50Qa"
#   1e40     → "1.00e40"
static func formatar_numero(n: float) -> String:
	# Números pequenos: mostra inteiro
	if n < 1000.0:
		return str(floor(n))
	
	# Calcula qual sufixo usar (K, M, B, ...)
	# log10(1500) ≈ 3.17  → indice 1 → "K"
	# log10(1.5e9) ≈ 9.17 → indice 3 → "B"
	var indice: int = int(floor(log(n) / log(10.0) / 3.0))
	
	# Se ultrapassou os sufixos disponíveis, usa notação científica
	if indice >= SUFIXOS.size():
		return "%.2fe%d" % [n / pow(10.0, floor(log(n) / log(10.0))), int(floor(log(n) / log(10.0)))]
	
	# Senão, divide pela potência de 1000 e adiciona o sufixo
	var valor_reduzido: float = n / pow(1000.0, indice)
	return "%.2f%s" % [valor_reduzido, SUFIXOS[indice]]
