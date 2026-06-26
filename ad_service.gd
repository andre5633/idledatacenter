extends Node
## ══════════════════════════════════════════════════════════════════════════
##  AD SERVICE  —  abstracao de anuncios premiados (rewarded video).
##
##  Em producao (Android) usa o plugin AdMob via GDExtension.
##  No editor / desktop / sem plugin, cai num STUB que SIMULA o anuncio
##  (espera alguns segundos e entrega a recompensa) para podermos testar
##  toda a economia da carteira sem precisar do build Android.
##
##  Autoload (singleton global).
## ══════════════════════════════════════════════════════════════════════════

signal ad_carregado()
signal ad_recompensa(origem: String)   # usuario assistiu ate o fim -> creditar
signal ad_falhou(motivo: String)
signal ad_fechado()

const SIMULA_DURACAO := 2.0   # segundos do "anuncio" no modo stub

## ── Ativacao do AdMob real ──────────────────────────────────────────────────
## Deixe FALSE ate ter o plugin instalado no build Android (ver ADMOB.md).
## Quando ligar, cole o codigo do plugin em _mostrar_real() (template abaixo).
const USAR_ADMOB_REAL := false

## ── IDs do AdMob (app "Data Center Idle") ───────────────────────────────────
## ID de TESTE oficial do Google: use durante TODO o desenvolvimento
## (nao gera receita e nao corre risco de ban por auto-clique).
const REWARDED_AD_UNIT_ID_TESTE := "ca-app-pub-3940256099942544/5224354917"
## ID REAL do bloco premiado "Recompensa - Video 500 tokens".
## Use SO no build final de producao (release na Play Store).
const REWARDED_AD_UNIT_ID_REAL  := "ca-app-pub-6284170109272325/3643761331"
## App ID: ca-app-pub-6284170109272325~3955173989
##   -> NAO entra aqui. Vai na config do plugin AdMob (vira APPLICATION_ID no
##      AndroidManifest). E por app, nao por anuncio.

## Qual ad unit usar agora. Mantenha TESTE ate publicar.
const REWARDED_AD_UNIT_ID := REWARDED_AD_UNIT_ID_TESTE

var _ocupado : bool = false


func usando_real() -> bool:
	return USAR_ADMOB_REAL and OS.get_name() == "Android"


func ocupado() -> bool:
	return _ocupado


func mostrar_rewarded(origem: String = "ad") -> void:
	if _ocupado:
		return
	if usando_real():
		_mostrar_real(origem)
	else:
		_mostrar_stub(origem)


# ─── Integracao real (Android) ──────────────────────────────────────────────
# IMPORTANTE: o codigo do plugin abaixo fica COMENTADO para o projeto continuar
# compilando no desktop (onde o plugin nao existe). Ao instalar o plugin no build
# Android (ver ADMOB.md), descomente e ajuste os nomes conforme a versao.
#
# A chave do "teste real": antes de mostrar o anuncio, setamos as opcoes de SSV
# com user_id (nosso) e custom_data (o task_id). O Google entao chama nosso
# endpoint /v1/tarefas/ssv/admob assinado, e o SERVIDOR credita os tokens.
func _mostrar_real(origem: String) -> void:
	# --- TEMPLATE poing-studios/godot-admob-plugin (Godot 4) ---------------
	# var ssv := ServerSideVerificationOptions.new()
	# ssv.set_user_id(str(API.user_id))     # quem creditar
	# ssv.set_custom_data(origem)           # task_id (ex.: "ad_video")
	#
	# var load_cb := RewardedAdLoadCallback.new()
	# load_cb.on_ad_loaded = func(ad: RewardedAd):
	#     ad.set_server_side_verification_options(ssv)
	#     ad_carregado.emit()
	#     var content_cb := FullScreenContentCallback.new()
	#     content_cb.on_ad_dismissed_full_screen_content = func():
	#         _ocupado = false
	#         ad_fechado.emit()
	#     ad.set_full_screen_content_callback(content_cb)
	#     ad.show(OnUserEarnedRewardListener.new())   # on_user_earned_reward -> SSV no servidor
	# load_cb.on_ad_failed_to_load = func(err):
	#     _ocupado = false
	#     ad_falhou.emit(str(err))
	#
	# _ocupado = true
	# RewardedAdLoader.new().load(REWARDED_AD_UNIT_ID, AdRequest.new(), load_cb)
	# -----------------------------------------------------------------------
	push_warning("AdService: USAR_ADMOB_REAL ligado mas plugin nao colado; caindo no stub. Ver ADMOB.md.")
	_mostrar_stub(origem)


# ─── Stub (editor / testes) ─────────────────────────────────────────────────
func _mostrar_stub(origem: String) -> void:
	_ocupado = true
	ad_carregado.emit()
	await get_tree().create_timer(SIMULA_DURACAO).timeout
	_ocupado = false
	ad_recompensa.emit(origem)
	ad_fechado.emit()
