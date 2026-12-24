import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/widgets.dart';

/// Singleton que encapsula Firebase Analytics.
///
/// Todos os métodos são no-op silenciosos enquanto Firebase não estiver
/// configurado (firebase_options.dart com valores reais). Quando configurado,
/// os eventos aparecem automaticamente no console sem mudança de código.
class AnalyticsService {
  AnalyticsService._();
  static final AnalyticsService instance = AnalyticsService._();

  FirebaseAnalytics? _analytics;

  @visibleForTesting
  set analytics(FirebaseAnalytics? valor) => _analytics = valor;

  void init() {
    try {
      _analytics = FirebaseAnalytics.instance;
    } catch (e) {
      debugPrint('[Analytics] Firebase não disponível: $e');
    }
  }

  /// Observers para o GoRouter, que geram screen_view nas 11 telas.
  ///
  /// Passa pelo mesmo guard dos eventos: se o Firebase não subiu, devolve
  /// lista vazia em vez de estourar. Importa porque `appRouter` é um `final`
  /// global e tocar em `FirebaseAnalytics.instance` ali derrubaria o app na
  /// primeira navegação.
  List<NavigatorObserver> get observers => _analytics == null
      ? const []
      : [FirebaseAnalyticsObserver(analytics: _analytics!)];

  /// Liga/desliga a coleta de dados de uso (Analytics + Crashlytics).
  /// Respeita a escolha do usuário no opt-out de Ajustes (LGPD).
  Future<void> setCollectionEnabled(bool enabled) async {
    try {
      await _analytics?.setAnalyticsCollectionEnabled(enabled);
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(enabled);
    } catch (_) {}
  }

  Future<void> _log(String name, [Map<String, Object>? params]) async {
    if (_analytics == null) return;
    try {
      // Tudo vai como texto: o SDK descarta booleano e número chegava vazio no
      // GA4. Único caminho para logEvent, então o conserto vale para todos.
      await _analytics!.logEvent(
        name: name,
        parameters: params?.map((k, v) => MapEntry(k, '$v')),
      );
    } catch (_) {}
  }

  // ── Eventos ──────────────────────────────────────────────────────────────
// ── Ativação ─────────────────────────────────────────────────────────────
  // Mede o funil do primeiro minuto, que hoje é cego: sabemos quantos
  // instalam e quantos ficam, mas não onde desistem no meio.

  /// Passo do onboarding alcançado, de 1 a 5.
  Future<void> logOnboardingStep(int passo) =>
      _log('onboarding_step', {'step': passo});

  /// Usuário pulou o onboarding, e em que passo.
  Future<void> logOnboardingSkipped(int passo) =>
      _log('onboarding_skipped', {'step': passo});

  /// Onboarding concluído. Junta as três escolhas num evento só para dar
  /// para cruzar retenção com o que a pessoa escolheu logo na entrada.
  Future<void> logOnboardingDone({
    required String emocao,
    required bool dadosDeUso,
    required bool notificacao,
  }) =>
      _log('onboarding_done', {
        'emotion_id': emocao,
        'usage_data': dadosDeUso,
        'notif_opt_in': notificacao,
      });

  /// Resposta ao pedido de permissão de notificação.
  ///
  /// [origem] separa quem aceitou no onboarding de quem foi ligar depois em
  /// Ajustes: são momentos muito diferentes de intenção.
  /// [pediu] é a intenção declarada antes do diálogo do sistema. Com os dois
  /// campos dá para separar "não quis" de "quis e o Android negou": o primeiro
  /// é problema de copy, o segundo é permissão já queimada por recusa anterior.
  Future<void> logNotifPermission({
    required bool concedida,
    required String origem,
    bool? pediu,
  }) =>
      _log('notif_permission', {
        'granted': concedida,
        'source': origem,
        if (pediu != null) 'asked': pediu,
      });

  /// Notificação agendada, com o horário escolhido. O horário importa: se a
  /// maioria escolher a noite, o conteúdo do aviso deveria mudar de tom.
  Future<void> logNotifScheduled(int hora) =>
      _log('notif_scheduled', {'hour': hora});

  // ── Retenção ─────────────────────────────────────────────────────────────

  /// Usuário abriu o app tocando na notificação. É a medida direta de se o
  /// canal de retorno funciona.
  Future<void> logNotifOpened(int numero) =>
      _log('notif_opened', {'psalm_number': numero});

  /// App aberto pelo widget da tela inicial. Sem número = widget no fallback
  /// (sem agenda para hoje). KPI: sessões via widget.
  Future<void> logWidgetOpened(int? numero) => _log(
      'widget_opened', numero == null ? null : {'psalm_number': numero});

  /// Leitura de fato, não só abertura de tela.
  ///
  /// psalm_opened dispara no instante em que a tela monta e mede intenção;
  /// este só dispara depois de tempo em tela, e é o proxy honesto de ativação.
  Future<void> logPsalmReadComplete(int numero, int segundos) =>
      _log('psalm_read_complete', {
        'psalm_number': numero,
        'seconds': segundos,
      });

  // ── Propriedades de usuário ──────────────────────────────────────────────
  // Valem mais que os eventos: permitem cortar retenção por segmento.

  Future<void> _setProp(String nome, String? valor) async {
    if (_analytics == null) return;
    try {
      await _analytics!.setUserProperty(name: nome, value: valor);
    } catch (_) {}
  }

  /// Se a pessoa tem notificação ligada. Cruzar isto com retenção é a
  /// pergunta mais importante que o app ainda não sabe responder.
  Future<void> setNotifEnabled(bool ligada) =>
      _setProp('notif_enabled', ligada ? 'true' : 'false');

  /// Emoção escolhida no onboarding.
  ///
  /// Mesma granularidade agregada de collection_id (ver logCollectionOpened):
  /// um rótulo de curadoria entre oito, nunca texto livre nem estado de saúde
  /// declarado pela pessoa.
  Future<void> setEmocaoInicial(String emocaoId) =>
      _setProp('emocao_inicial', emocaoId);

  /// Emoção vigente: onboarding e troca em Ajustes. `emocao_inicial` não muda.
  Future<void> setEmocaoAtual(String emocaoId) =>
      _setProp('emocao_atual', emocaoId);


  /// Usuário abriu a tela de leitura de um Salmo.
  Future<void> logPsalmOpened(int numero) =>
      _log('psalm_opened', {'psalm_number': numero});

  /// Um dia entrou na Jornada (primeira leitura do Salmo do dia no dia).
  Future<void> logJornadaDia(int dias) => _log('jornada_dia', {'dias': dias});

  /// Card do e-book visível na Home (1x por dia por estado).
  Future<void> logEbookProgressView(String id, String estado, int dias) =>
      _log('ebook_progress_view',
          {'ebook_id': id, 'state': estado, 'streak_days': dias});

  /// E-book liberado. `source`: jornada | migracao | compra | apoio | restauracao.
  Future<void> logEbookUnlocked(String id, int dias, String origem) =>
      _log('ebook_unlocked',
          {'ebook_id': id, 'streak_days': dias, 'source': origem});

  /// Toque em liberar um e-book pago (antes de abrir o Play).
  Future<void> logEbookPurchaseStart(String id, double preco) =>
      _log('ebook_purchase_start', {'ebook_id': id, 'price': preco});

  /// Leitor aberto. `source`: card_novo | card_continuar | card_reler | link.
  Future<void> logEbookOpened(String id, String origem,
          {required bool primeira}) =>
      _log('ebook_opened',
          {'ebook_id': id, 'source': origem, 'first_open': primeira});

  /// Dia N lido até o fim, uma vez por dia do e-book.
  Future<void> logEbookDayRead(String id, int dia, int total) =>
      _log('ebook_day_read',
          {'ebook_id': id, 'day': dia, 'days_read_total': total});

  /// Usuário favoritou ou desfavoritou um Salmo.
  Future<void> logPsalmFavorited(int numero, {required bool added}) =>
      _log('psalm_favorited', {
        'psalm_number': numero,
        'action': added ? 'add' : 'remove',
      });

  /// Usuário compartilhou uma imagem de versículo.
  Future<void> logPsalmShared(int numero, int verseIndex, String background,
          {String format = 'square'}) =>
      _log('psalm_shared', {
        'psalm_number': numero,
        'verse_index': verseIndex,
        'background': background,
        'format': format,
      });

  /// A oferta "Enviar para alguém" apareceu na leitura. `trigger`: audio | jornada.
  Future<void> logSendOfferShown(int numero, String trigger) =>
      _log('send_offer_shown', {'psalm_number': numero, 'trigger': trigger});

  /// Usuário tocou na oferta e foi para o compositor.
  Future<void> logSendOfferTapped(int numero) =>
      _log('send_offer_tapped', {'psalm_number': numero});

  /// Usuário abriu uma coleção temática.
  ///
  /// Loga só o `id` agregado — nunca o título ("Ansiedade", "Luto"), que
  /// vincularia estado emocional/religioso ao device (dado sensível, LGPD Art. 11).
  Future<void> logCollectionOpened(String id) =>
      _log('collection_opened', {'collection_id': id});

  /// Toque na Home. [target]: ler, reler, colecao, respirar, apoiar,
  /// natal ou ano_novo (dias especiais).
  /// [collectionId] só com `colecao` (id agregado, nunca o título).
  Future<void> logHomeTap(String target, {String? collectionId}) =>
      _log('home_tap', {
        'target': target,
        if (collectionId != null) 'collection_id': collectionId,
      });

  /// Um ciclo completo de respiração (9s) em /respirar.
  Future<void> logRespirarConcluido() => _log('respirar_concluido');

  /// Usuário realizou uma busca.
  Future<void> logSearch(String query, bool hasResults) =>
      _log('psalm_search', {
        'query_length': query.length,
        'has_results': hasResults,
      });

  /// Usuário tocou no player de áudio.
  Future<void> logAudioPlayed(int numero) =>
      _log('audio_played', {'psalm_number': numero});

  // ── Apoio e avaliação ────────────────────────────────────────────────────
  // O funil do apoio é cego sem estes eventos: dá para saber quantos apoiaram,
  // mas não quantos viram o pedido — e é a razão entre os dois que diz se o
  // pedido está no momento certo ou se está só incomodando.

  /// Prompt nativo da In-App Review pedido ao sistema.
  ///
  /// "Pedido", não "mostrado": o Google decide se exibe, e não devolve essa
  /// informação. A contagem de sessões e de leituras vai junto para dar para
  /// checar se a regra de elegibilidade está disparando onde deveria.
  Future<void> logReviewPromptRequested({
    required int sessionCount,
    required int reads,
  }) =>
      _log('review_prompt_requested', {
        'session_count': sessionCount,
        'reads': reads,
      });

  /// Pedido de apoio exibido. [surface] é `sheet` ou `card`; [exposureN] é a
  /// enésima exposição desta instalação (teto de 3 na vida).
  Future<void> logSupportPromptShown({
    required String surface,
    required int exposureN,
  }) =>
      _log('support_prompt_shown', {
        'surface': surface,
        'exposure_n': exposureN,
      });

  /// Resposta ao pedido: `yes`, `no`, `dismiss` ou `never`.
  ///
  /// `no` é o "Nem tanto"; `dismiss` é fechar sem responder (arrastar, tocar
  /// fora, botão voltar); `never` é "Não perguntar de novo".
  ///
  /// [surface] é `sheet` ou `card`. Sem ele, os dois `dismiss` caíam no mesmo
  /// balde e não havia como saber se o X do card e o fechamento do sheet têm
  /// taxas diferentes — que é a única pergunta que o evento responde.
  Future<void> logSupportPromptAnswer(
    String answer, {
    String surface = 'sheet',
  }) =>
      _log('support_prompt_answer', {'answer': answer, 'surface': surface});

  /// Valor escolhido na lista. É o id do produto, não o preço: o preço muda de
  /// moeda e de país, o id não.
  Future<void> logSupportValueSelected(String value) =>
      _log('support_value_selected', {'value': value});

  Future<void> logSupportPurchaseCompleted(String value) =>
      _log('support_purchase_completed', {'value': value});

  Future<void> logSupportPurchaseCanceled() =>
      _log('support_purchase_canceled');

  Future<void> logSupportPurchaseError(String code) =>
      _log('support_purchase_error', {'code': code});

  /// Tocou "Enviar o app para alguém" dentro do sheet.
  Future<void> logSupportShare() => _log('support_share');

  /// Abriu o cliente de e-mail. [source] separa a sugestão de Ajustes do ramo
  /// "Nem tanto" do sheet: são intenções diferentes e merecem leitura separada.
  Future<void> logFeedbackEmailOpened(String source) =>
      _log('feedback_email_opened', {'source': source});

  /// Tocou num link que leva à ficha da Play Store.
  Future<void> logStoreRatingLinkTapped(String source) =>
      _log('store_rating_link_tapped', {'source': source});
}
