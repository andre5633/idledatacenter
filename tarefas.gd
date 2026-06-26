class_name Tarefas
extends RefCounted
## ══════════════════════════════════════════════════════════════════════════
##  TAREFAS  —  catalogo de formas de ganhar tokens.
##
##  Cambio: 100 tokens = R$ 0,01.  Logo:
##     500 tokens  = R$ 0,05   (1 anuncio premiado)
##  10.000 tokens  = R$ 1,00
##
##  tipo:
##    "ad"        -> anuncio premiado (AdService). Ja funciona (stub no editor).
##    "offerwall" -> mural de ofertas (Tapjoy/IronSource). Stub por enquanto.
##    "survey"    -> pesquisas pagas (Bitlabs/CPX). Stub por enquanto.
## ══════════════════════════════════════════════════════════════════════════

const LISTA: Array = [
	{
		"id":     "ad_video",
		"nome":   "Assistir video premiado",
		"desc":   "Veja um anuncio curto e ganhe tokens na hora.",
		"tokens": 500,          # R$ 0,05 por anuncio
		"tipo":   "ad",
		"limite": 20,           # max por dia
	},
	{
		"id":     "offerwall",
		"nome":   "Mural de ofertas",
		"desc":   "Instale apps e complete ofertas (ate R$ 15).",
		"tokens": 0,            # valor variavel definido pela offerwall
		"tipo":   "offerwall",
		"limite": 0,            # 0 = sem limite
	},
	{
		"id":     "survey",
		"nome":   "Pesquisas pagas",
		"desc":   "Responda pesquisas e ganhe mais (ate R$ 3).",
		"tokens": 0,
		"tipo":   "survey",
		"limite": 0,
	},
]


static func por_id(id: String) -> Dictionary:
	for t in LISTA:
		if t.get("id", "") == id:
			return t
	return {}
