// Changelog:
// 2026-12-07: Estação Caixa (pedido completo com valores) e título de categoria.
// - O Caixa (KitchenPrintStation.cashier) é reservado e impresso como as outras
//   estações (_printOrder, claim cashier). Com "uma comanda só", só cozinha e
//   copa entram no ticket combinado (settings.combinableStations) e o Caixa
//   imprime o seu cupom à parte (automático, reimpressão e teste).
// - _stationPrintedAt lê cashier_printed_at para o Caixa.
// - Antes de montar o cupom, busca a categoria dos produtos
//   (catalogCategoryLookup, com cache; falha = cupom sem título) e passa
//   categoryNames aos builders. O Caixa usa sempre o estilo texto.
// Changelog:
// 2026-11-30: Impressão pelo serviço local do Windows (SambaTicket Impressão).
// - As impressões (comanda automática e recuperação, "Imprimir / Reimprimir
//   comanda", via _printOrder/_printOrderCombined, e o "Testar impressão")
//   passaram a chamar printKitchenTicket (kitchen_print_dispatch.dart): tentam
//   o serviço local (estilo texto, impressora da estação) e, se não der, usam
//   o navegador como antes, na mesma chamada. A reserva (claim) no servidor é a
//   mesma; reimpressão e teste usam jobId novo. Estilo gráfico continua só
//   pelo navegador.
// - Modo "uma comanda só": se este aparelho ganhou só uma das estações, imprime
//   na impressora dessa estação; com várias, usa a da cozinha (estação
//   combined do serviço).
// - Novo aviso "Configurar Impressora" (LocalPrintAgentGate) e cartão de status
//   (LocalPrintAgentStatusCard), de local_print_agent_prompt.dart, dentro dos
//   controles de impressão. _testPrint recebe o ref e mostra o resultado e o
//   erro (código e mensagem) por mais tempo na tela.
// - Textos de "Imprimir sem confirmar" e das estações atualizados para
//   explicar o serviço local e o atalho --kiosk-printing como alternativa.
// Changelog:
// 2026-11-27: Perfil Quiosque ('kiosk') com o MESMO painel da casa noturna.
// - _DashboardProfile.kiosk (textos "PAINEL DO QUIOSQUE", routeValue 'kiosk');
//   atalhos compartilhados com venue via _venueActions (uma lista só).
// - Pedidos de mesa (_OnSiteOrdersSection): condição "profile == venue" virou
//   profile.usesVenuePanel (venue ou kiosk).
// 2026-11-23: Modo "uma comanda só" (kitchenPrintSettingsProvider.combine).
// - Painel de impressão: novo interruptor "Juntar em uma comanda", visível só
//   quando há mais de uma estação ligada neste computador.
// - Com settings.combined (combine ligado e mais de uma estação ligada), a
//   comanda automática, a recuperação (_catchUpPrints, via _autoPrint), o
//   "Imprimir / Reimprimir comanda" do pedido e o "Testar impressão" geram UM
//   ticket com os itens das estações (seções COZINHA e COPA), por
//   _printOrderCombined(): reserva cada estação com claimForPrint(station)
//   (claims independentes, sem mudança no servidor) e imprime só as que este
//   aparelho ganhou; estação já impressa em outro aparelho ou sem itens fica
//   de fora. Pedido de uma estação só sai como ticket normal.
// - Desligado (padrão), nada muda: um ticket por estação, como antes.
// - Demais fluxos inalterados: reserva no servidor, "Impressa", recuperação de
//   pedidos recentes, papéis, som, alertas, scanner e rotas.
// 2026-11-17: "Pedido pronto" só envia mensagem no Balcão.
// - _sendReady(): pedido de comanda (order.isInTab) apenas marca como pronto;
//   não abre o WhatsApp nem envia mensagem ao cliente (o atendente leva o
//   pedido até a mesa). Pedido do Balcão (sem comanda) continua igual: abre o
//   WhatsApp com a mensagem para o cliente retirar e marca como pronto; pronto
//   de novo só reenvia.
// - Pedido de comanda já pronto não mostra mais "Pedido pronto" / "Reenviar no
//   WhatsApp" (card da lista, card da comanda e detalhe); no detalhe continua
//   o "Desfazer pronto".
// - Estado, etapas e RPCs (fn_set_bar_order_ready) inalterados.
// Changelog:
// 2026-11-15 (2): Estações ligadas por aparelho.
// - O painel deixa de ter uma estação única: cada estação (Cozinha, Copa) tem
//   interruptor próprio. Texto: "Este computador imprime somente os itens das
//   estações ligadas." Para duas impressoras no mesmo computador, o painel é
//   aberto em dois atalhos do Chrome (um perfil por estação); cada perfil tem
//   as suas preferências e a sua impressora.
// - Impressão automática e manual percorrem as estações ligadas: um pedido
//   misto gera um ticket por estação. Falha em uma estação não impede a outra.
//   Recuperação (_catchUpPrints) considera pedidos com itens de qualquer
//   estação ligada.
// - Teste de impressão imprime um ticket de teste por estação ligada.
// - "Impressa" e "Comanda da ... impressa às": mostram as estações ligadas.
// - Demais fluxos inalterados.
// Changelog:
// 2026-11-15: Impressão por estação (COZINHA / COPA).
// - Painel de impressão: novo seletor "Estação deste computador" (Cozinha |
//   Copa, kitchenPrintSettingsProvider.station) com o texto "Este computador
//   imprime somente os itens da estação selecionada."; o rótulo da comanda
//   automática mostra a estação.
// - _printOrder() recebe a estação: reserva com claimForPrint(station) (claim
//   independente por estação no servidor), monta o ticket só com os itens da
//   estação e não imprime se o pedido não tem itens dela (ticket null).
// - Impressão automática e recuperação (_autoPrint / _catchUpPrints) deixam de
//   usar order.isPrinted (kitchen_printed_at) para bloquear: quem decide é o
//   claim da estação no servidor, então a cozinha impressa não bloqueia a
//   copa. A recuperação ainda pula pedidos que já vieram com itens e nenhum é
//   da estação do computador.
// - Impressão manual/reimpressão usa a estação configurada; sem itens da
//   estação mostra aviso em vez de imprimir.
// - Teste de impressão usa a estação configurada (aparece no ticket).
// - "Impressa" / "Comanda impressa às": passam a refletir a estação deste
//   computador (_stationPrintedAt: kitchen_printed_at para cozinha e
//   bar_printed_at para copa, gravados pelo claim).
// - Demais fluxos inalterados.
// 2026-11-14 (2): Comanda por mesa (migrations 20261114000050 e 000060).
// - "Pedidos de mesa": um card por comanda ativa (dashboardOrdersProvider.tabs)
//   com ponto, situação (Comanda aberta / Conta pedida), total a receber
//   (tabTotalCents), os pedidos da comanda (cada um com "Confirmar pedido",
//   "Pedido pronto" e "Entregue") e o botão "Marcar comanda como paga" (payTab,
//   com confirmação). O botão fica desabilitado enquanto houver pedido
//   aguardando confirmação (o servidor recusaria com TAB_HAS_PENDING_ORDERS) e
//   durante o pagamento (busyTabIds).
// - Pedido de comanda (isInTab) sai da lista plana enquanto a comanda estiver
//   ativa. Se as comandas não carregarem, ele continua na lista plana (nenhum
//   pedido some do Dashboard).
// - Pedido de comanda não tem "Marcar como pago", "Ler código e entregar" nem
//   "A RECEBER" por pedido: o pagamento é da comanda e a entrega é o botão
//   "Entregue" (markDelivered). Avisos do sheet ajustados.
// - billAlert: ao cliente pedir a conta, toca o som dos pedidos e aparece um
//   aviso (ref.listen, nunca no build).
// - Interruptor "Atendimento: Balcão / Comanda na mesa" (barAdminControllerProvider
//   .setServiceMode), só para organizações com TenantFeature.barAdmin. Vale só
//   para pedidos novos; comandas abertas continuam até serem pagas.
// - _formatAmount passou a usar _formatCents (mesmo resultado).
// - Nada mais alterado: som, impressão, WhatsApp, scanner, papéis e rotas.
// Changelog:
// 2026-11-14: Pedido sem pagamento online (payment_mode on_site do bar).
// Status novos: 'pending_confirmation' (enviado, aguardando a casa aceitar) e
// 'confirmed' (aceito, em preparo, ainda não pago). O fluxo online ('pending'
// -> 'paid') não mudou.
// - Botão "Confirmar pedido" (card e sheet) no pedido 'pending_confirmation':
//   chama confirmOrder do controller e, com a comanda automática ligada,
//   imprime a comanda na confirmação (a cozinha precisa dela agora, não só
//   quando o pagamento for registrado). A reserva no servidor garante uma
//   única comanda por pedido: o alerta 'paid' depois não duplica.
// - Botão "Marcar como pago" (card e sheet) no pedido 'confirmed': chama
//   markPaid; é o atendente registrando o valor batido na maquininha.
// - Valor em destaque no pedido do modo on_site ainda não pago: "A RECEBER"
//   com o total em fonte grande no card e caixa "VALOR A RECEBER" no sheet.
// - "Pedido pronto", WhatsApp, comanda e recuperação de pedidos recentes
//   passaram de isPaid para isAccepted (confirmado ou pago). "Ler código e
//   entregar" continua exigindo pago (fn_redeem_bar_order).
// - Rótulos: etapa "Aguardando confirmação" / "Em preparo" / "Pronto",
//   destaque "NOVO PEDIDO · AGUARDANDO CONFIRMAÇÃO" e avisos do sheet para os
//   dois status novos. _autoPrint passou a receber tenantId e tenantName (era
//   Tenant) para ser chamado também pela confirmação.
// - Som, alertas, controllers, scanner, rotas e demais seções inalterados.
// Changelog:
// 2026-11-13: Estilo da comanda por aparelho (Texto / Gráfico).
// - Novo seletor de estilo ao lado de 58/80 mm em "Pedidos de mesa" (grava em
//   kitchenPrintSettingsProvider.setStyle, por aparelho).
// - O estilo escolhido vale na comanda automática, no botão "Imprimir /
//   Reimprimir comanda" do pedido e em "Testar impressão" (no estilo texto, o
//   teste imprime a régua de colunas). _printOrder passou a receber style.
// - Nada mais alterado: reserva no servidor, comanda automática, recuperação
//   de pedidos recentes, papéis, som, alertas, scanner e rotas.
// 2026-11-07: Novo atalho "Avaliações" no Acesso rápido do perfil de casa
// (venue), logo depois de "Bar & QR Codes": abre /tenants?target=reviews ->
// /reviews?tenant=<id> (ReviewsPage). Aparece só para quem tem
// TenantFeature.reviews (owner, admin, producer e group_manager), pelo mesmo
// mapa _actionFeatures dos demais atalhos. Nada mais alterado.
// 2026-11-06: Atalhos do Dashboard (cards e botão principal) passaram de
// context.go para context.push, mantendo o Dashboard na pilha para a seta de
// voltar das telas destino.
// 2026-11-04: Impressão da comanda da cozinha (térmica 58/80 mm, pelo
// navegador). Só na versão web (kitchenPrintSupported).
// - Controles em "Pedidos de mesa", abaixo do som: interruptor "Comanda
//   automática" (por aparelho), largura do papel (58/80 mm), "Testar
//   impressão" e "Imprimir sem confirmar" (como configurar o Chrome).
// - Automático: quando um pedido pago chega (alerta), imprime a comanda se o
//   interruptor estiver ligado. Ao terminar de carregar (abrir, recarregar,
//   "Tentar novamente"), imprime também os pedidos pagos nos últimos 15
//   minutos que ainda não saíram, para uma recarga não perder pedido. A
//   reserva no servidor (claimForPrint) garante uma única comanda por pedido,
//   mesmo com dois aparelhos ligados.
// - Manual: botão "Imprimir comanda" / "Reimprimir comanda" no sheet do pedido
//   pago, com "Comanda impressa às HH:MM"; o card mostra "Impressa". A comanda
//   não leva e-mail, telefone nem código de retirada.
// - Nada mais alterado: papéis, nome do cliente, pedido pronto, som, alertas,
//   scanner e rotas.
// Changelog:
// 2026-11-04: Fontes maiores no Dashboard, sem mexer no layout responsivo.
// - A escala de texto (1.10 / 1.15 / 1.20 por largura) é aplicada nas rotas
//   de gestão por ManagementTextScale (app.dart), não nesta página. Aqui só
//   entram exceções: cards de estatísticas (_buildStatCard) e a saudação
//   (displaySmall) ficam em FixedTextScale, com tamanho original. Nada mais
//   alterado.
// Changelog:
// 2026-11-04: WhatsApp no "Pedido pronto" (sem API paga). O botão do card e do
// sheet abre https://wa.me/<telefone> com a mensagem pronta (nome, mesa,
// itens, código e link da página pública do pedido, onde o cliente vê o QR
// Code) e marca o pedido como pronto (markReady). Depois de pronto, o botão
// vira "Reenviar no WhatsApp" e só reenvia. O WhatsApp abre antes de qualquer
// await, para o navegador não bloquear a aba. Telefone inválido: o pedido
// ainda é marcado como pronto e aparece um aviso. Montagem do link e da
// mensagem em orders/domain/whatsapp_link.dart. Nada mais alterado.
// 2026-11-01: Pedido pronto do bar (etapas "Em preparo", "Pronto", "Entregue").
// - Etiqueta de etapa no card e no sheet: Em preparo (pago, ainda não pronto),
//   Pronto (metadata.ready_at, SambaOrder.isReady) e Entregue (leitura do QR
//   no check-in). A entrega continua só pelo scanner; não há botão manual de
//   "Entregue".
// - Botão "Pedido pronto" no card e no sheet (pedido pago, não pronto e não
//   entregue) e "Desfazer pronto" no sheet; ambos usam markReady/clearReady do
//   controller e mostram a mensagem de erro em SnackBar. Botões desabilitados
//   enquanto a ação roda (busyIds). Quem vê a seção é quem já pode operar:
//   gestores e check-in; o servidor valida o papel.
// - Nada mais alterado: papéis, nome do cliente, som, alertas, destaque,
//   scanner e rotas.
// Changelog:
// 2026-10-31 (3): Nome do cliente nos pedidos de mesa.
// - O card do pedido mostra o nome de quem fez o pedido (order.customerName)
//   logo abaixo da mesa, em uma linha (reticências se for longo), e o sheet do
//   pedido mostra o mesmo nome sob o título. Nome vazio não ocupa espaço.
// - Somente o nome: e-mail e telefone continuam fora da tela. Nada mais
//   alterado: papéis, som, alertas, destaque, entrega, rotas e controllers.
// Changelog:
// 2026-10-31 (2): Dashboard por papel do membro (etapa 3 do controle de
// acesso; usa tenant_permissions.dart e Tenant.role).
// - O Dashboard deixa de assumir que todo usuário é gestor. Papéis owner,
//   admin, producer e group_manager (TenantRole.isManager) mantêm o Dashboard
//   completo, exatamente como antes. Os demais papéis veem só o que as
//   respectivas funções permitem:
//   checkin = card Check-in + seção Pedidos de mesa; finance = estatísticas e
//   telas financeiras; viewer = estatísticas e leitura de pedidos/ingressos.
// - Fail-closed: enquanto as organizações carregam, ou se falharem, a página
//   mostra só a saudação com carregando / "Tentar novamente"; sem lista de
//   organizações vazia nenhum atalho aparece.
// - Atalhos do "Acesso rápido" filtrados por TenantFeature (mapa
//   _actionFeatures). Um atalho aparece se o usuário tem a função em ao menos
//   uma organização. "Termos & Suporte" e atalhos desconhecidos só aparecem
//   para gestores. O onTap de cada atalho não mudou.
// - Destaque "criar evento" só com TenantFeature.createEvent. Estatísticas só
//   com TenantFeature.dashboardStats (o RPC nem é chamado sem ela); o card
//   "A receber" só para quem acessa pagamentos (gestores e finance).
// - Pedidos de mesa: a seção só abre canal Realtime nas organizações em que o
//   usuário tem TenantFeature.onSiteOrders. Para gestores segue só no perfil
//   venue, como antes; para quem não é gestor (check-in) aparece sempre que
//   houver acesso.
// - Esconder atalhos não é segurança: rotas e dados são protegidos no servidor
//   (RLS/Edge Functions) e, na próxima etapa, pela guarda do router.dart. A
//   correção do notebook (IntrinsicHeight), som, alertas, sheet do pedido,
//   controllers e rotas foram preservados.
// Changelog:
// 2026-10-31: Corrige tela em branco no notebook (>= 600 px). O Row de
// estatísticas (_buildStats) usa crossAxisAlignment.stretch dentro do
// SingleChildScrollView, onde a altura é ilimitada ("BoxConstraints forces an
// infinite height", dashboard_page.dart:341). Em release o erro aparecia como
// "Null check operator used on a null value" e o corpo da página não era
// desenhado. Correção: Row envolvido em IntrinsicHeight (cards com a mesma
// altura, preservado). Layout < 600 px (Column), som, alertas, controllers,
// rotas e demais seções inalterados.
// Changelog:
// 2026-10-21: Pedidos de mesa abrem o pedido para o atendente conferir e
// entregar.
// - Todo card de pedido de mesa agora é clicável (antes só o card destacado
//   reagia, e apenas para dispensar o destaque). O toque abre um bottom sheet
//   (_OrderDetailSheet) com mesa, código de retirada em destaque, horário,
//   valor, status e a lista de itens (quantidade x produto). O sheet recarrega
//   o pedido ao abrir (o Realtime não traz itens) e observa
//   dashboardOrdersProvider.
// - A entrega continua sendo a leitura do código no check-in: o botão "Ler
//   código e entregar" abre /checkin/bar?tenant=<id> (redeem-bar-order). Ao
//   entregar, fn_redeem_bar_order grava metadata.delivered_at; o UPDATE chega
//   pelo Realtime e o card passa a mostrar "Entregue" (SambaOrder.isDelivered).
// - Pedido pendente, cancelado, falho ou reembolsado bloqueia o botão com
//   aviso; pedido entregue esconde o botão e mostra o horário.
// - _tableLabel, _statusLabel, _formatAmount e _formatOrderTime passaram a
//   static (reaproveitados pelo sheet). Som, destaque, alertas e o resto do
//   arquivo preservados.
// Changelog:
// 2026-10-19 (2): Pedidos de mesa — identificação, valor e pagamento.
// - Mesa: o card mostra metadata['point_label'] (gravado por create-bar-order
//   junto de point_code); sem ponto no QR, fallback "Mesa não identificada".
// - Valor: gross_amount vem em reais (texto em SambaOrder.grossAmount); o card
//   mostra o total formatado e omite o valor se não for numérico.
// - O pedido do bar nasce 'pending' e é pago depois. O destaque agora indica
//   o momento: "NOVO PEDIDO · AGUARDANDO PAGAMENTO" (pending/processing),
//   "PEDIDO PAGO" (quando o controller emite o alerta kind paid) ou
//   "NOVO PEDIDO" (outros status). O mesmo som toca nos dois alertas; o
//   ref.listen continua reagindo a qualquer NewOrderAlert novo.
// 2026-10-19: Notificação sonora de novos pedidos de mesa (channel = 'on_site').
// - Nova seção "Pedidos de mesa" entre as estatísticas e o "Acesso rápido",
//   exibida somente no perfil venue (o bar é exclusivo desse perfil).
// - O som vale para TODAS as organizações ativas do usuário: a seção observa
//   tenantControllerProvider e, para cada organização, dashboardOrdersProvider
//   (um canal Realtime por organização, com dedupe por order.id no controller).
// - O som só toca dentro de ref.listen, quando surge um NewOrderAlert novo
//   (nunca no build()). Carga inicial, UPDATE e rebuilds não tocam.
// - Botão "Ativar som dos pedidos" (interação do usuário desbloqueia o áudio
//   do navegador) e indicador de som ativo/inativo (orderSoundEnabledProvider).
// - Pedido novo fica destacado até o controller remover o destaque (30 s) ou
//   até o toque no card. Mesa: a chave em metadata não está confirmada, então
//   o card mostra "Mesa não identificada". Sem dados do cliente na tela.
// - Estados de carregamento, erro (com "Tentar novamente") e falha de conexão
//   em tempo real (com "Reconectar"). Máximo de 10 pedidos mais recentes.
// - DashboardPage continua ConsumerWidget; resto do arquivo inalterado.
// 2026-10-18: Atalho "Bar & QR Codes" no "Acesso rápido" do perfil venue (logo
// após "Catálogo"), abrindo /tenants?target=bar-admin -> /bar-admin?tenant=<id>
// (rota registrada em router.dart na mesma data, BarAdminPage). Só venue: o
// bar depende do catálogo, que também é exclusivo desse perfil. Venue passa de
// 12 para 13 atalhos (o último card fica sozinho na linha no layout de 2
// colunas, como já ocorre no perfil group). Nenhuma outra parte alterada.
// 2026-10-14: Rótulo "Ingressos vendidos" passa a "Ingressos vendidos (todos
// os eventos)": o número vem de get_dashboard_summary e soma ingressos
// emitidos/usados de todos os eventos das organizações ativas, enquanto o
// card de cada evento mostra vendidos, reservados e disponíveis só daquele
// evento. Nenhuma outra parte do arquivo foi alterada.
// 2026-10-10: Atalho "Membros" adicionado ao "Acesso rápido" dos perfis venue
// (casa noturna) e producer, que não o tinham (só o group tinha). Todos os
// perfis agora abrem /tenants?target=members (rota /members já registrada em
// router.dart, sem restrição de perfil em members_page.dart). Venue passa de 11
// para 12 atalhos e producer de 13 para 14 (números pares: nenhum card fica
// sozinho na linha no layout de 2 colunas). O onTap já tratava 'Membros'.
// Nenhuma outra parte do arquivo foi alterada.
// 2026-09-30: Atalho do Admin Geral na AppBar (ícone ao lado de "Sair"),
// exibido somente quando is_platform_admin() é verdadeiro
// (isPlatformAdminProvider) e abrindo /platform-admin. Nenhuma outra lógica
// alterada.
// 2026-09-29: Marcadores "Eventos ativos", "Ingressos vendidos" e "A receber"
// passam a ser populados via RPC get_dashboard_summary (dashboardSummaryProvider),
// agregando as organizações ativas do usuário. DashboardPage virou
// ConsumerWidget; enquanto carrega ou em erro os cards mostram '—'. Puxar para
// atualizar recarrega o resumo. Nenhuma outra parte alterada.
// 2026-09-25: Adicionado o atalho "Termos & Suporte" ao "Acesso rápido" dos
// três perfis (venue, producer, group), navegando para /termos-suporte
// (rota registrada em router.dart, TermsSupportPage com abas Termos/Suporte).
// Perfis passam de número par para ímpar (venue 10→11, producer e group
// 12→13); no layout de 2 colunas (>=760px) o último card fica sozinho na
// linha, ocupando metade da largura — mesmo comportamento já aceito no
// atalho "Configurações" (ver changelog de 2026-09-19). Nenhuma outra parte
// do arquivo foi alterada.
// 2026-09-23 (2): Venda de ingressos nos perfis producer e group. Cada um
// ganhou 7 atalhos que já existiam no painel da casa: Campanhas (cadastro de
// ingressos e preços e link de venda), Eventos (lista e edição), Ingressos,
// Pedidos, Pagamentos, Check-in e Notificações. Producer e group passam de 5
// para 12 atalhos (número par). Nenhuma rota nova: reaproveita
// /tenants?target=<x> e as rotas já registradas em router.dart. O perfil
// continua vindo de user.userMetadata['profile_type'] (venue por padrão).
// 2026-09-23: Painel da casa (venue) ganhou 4 atalhos: Ingressos, Pedidos,
// Pagamentos e Notificações, navegando para /tenants?target=tickets|orders|
// payments|notifications (rotas registradas em router.dart nesta data).
// Venue passa de 6 para 10 atalhos (número par, então o layout de 2 colunas
// não deixa card sozinho). Os perfis producer e group não foram alterados.
// 2026-09-19: Adicionada a ação "Eventos" ao perfil venue (único que não tinha
// atalho para a lista de eventos), navegando para /tenants?target=events (a
// rota /events, que exige tenantId, foi registrada em router.dart e lista
// EventsPage). "Produções" (producer) e "Agenda" (group) não foram alteradas:
// continuam abrindo /events/new diretamente. Venue passa de 5 para 6 atalhos.
// 2026-09-19: Adicionada a ação "Configurações" ao "Acesso rápido" dos três
// perfis (venue, producer, group), navegando para /tenants?target=settings (a
// rota /settings foi registrada em router.dart). Cada perfil passa de 4 para 5
// atalhos, então no layout de 2 colunas (>=760px) o último card fica sozinho na
// linha, ocupando metade da largura. Nenhuma outra parte do arquivo foi
// alterada.
// 2026-09-18: Item 6 (Dashboard) — Catálogo e Grupos agora navegam para
// /tenants?target=catalog e /tenants?target=groups (rotas já existentes em
// router.dart), no mesmo padrão de Campanhas/Check-in. Relatórios, Contratos,
// Repasses e Membros continuam em "coming soon": não há rota registrada para
// eles no router.dart, e o item 6 proíbe apontar para rota inexistente.
// 2026-09-18: _BrandMark — ícone graphic_eq_rounded substituído por
// assets/icons/icon.png (caminho relativo assumido a partir de
// apps/sambahub/pubspec.yaml; confirmar que está declarado em pubspec.yaml >
// flutter > assets). "Hub" em AppColors.orange, "Samba" mantém a cor padrão
// do tema (herdada de titleLarge).
// 2026-09-18: _BrandMark — removido o badge (Container wine com cantos
// arredondados + ClipRRect) que envolvia o ícone; agora o icon.png aparece
// solto, 30x30, BoxFit.contain (antes cover, que cortava a imagem).
// 2026-09-18: Relatórios, Contratos, Repasses e Membros agora navegam para
// /tenants?target=reports|contracts|settlements|members, pois as rotas
// /reports, /contracts, /settlements e /members foram registradas em router.dart.
// _showComingSoon permanece para qualquer atalho sem rota.
// Nenhuma outra parte do arquivo foi alterada.

import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/app_config.dart';

import '../../../core/services/catalog_category_lookup.dart';
import '../../../core/services/kitchen_print_dispatch.dart';
import '../../../core/services/kitchen_print_service.dart';
import '../../../core/services/order_sound_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/responsive_text_scale.dart';
import '../../bar/data/bar_admin_repository.dart' show BarAdminException;
import '../../bar/domain/bar_models.dart' show BarServiceMode;
import '../../bar/presentation/bar_admin_controller.dart'
    show barAdminControllerProvider;
import '../../orders/data/orders_repository.dart';
import '../../orders/domain/kitchen_ticket.dart';
import '../../orders/domain/order.dart';
import '../../orders/presentation/kitchen_print_settings.dart';
import '../../orders/presentation/local_print_agent_controller.dart';
import '../../orders/domain/whatsapp_link.dart';
import '../../platform_admin/presentation/platform_admin_controller.dart';
import '../../tenants/domain/tenant.dart';
import '../../tenants/domain/tenant_permissions.dart';
import '../../tenants/presentation/tenant_controller.dart';
import '../data/dashboard_repository.dart';
import 'dashboard_controller.dart';
import 'local_print_agent_prompt.dart';

/// Momento em que a comanda da [station] foi impressa (claim gravado no
/// pedido): kitchen_printed_at para cozinha, bar_printed_at para copa.
DateTime? _stationPrintedAt(SambaOrder order, KitchenPrintStation station) {
  if (station == KitchenPrintStation.kitchen) return order.printedAt;
  final key = station == KitchenPrintStation.cashier
      ? 'cashier_printed_at'
      : 'bar_printed_at';
  final value = order.metadata[key];
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

/// Linhas (estilo texto) que o serviço local de impressão recebe; null no
/// estilo gráfico (o serviço só imprime texto, o gráfico vai pelo navegador).
List<String>? _agentLines({
  required SambaOrder order,
  required String tenantName,
  required KitchenPrintSettings settings,
  required List<OrderPrintStation> stations,
  DateTime? printedAt,
  Map<String, String> categoryNames = const {},
}) {
  // O Caixa sempre sai em texto (o estilo gráfico não tem valores).
  if (settings.style != KitchenTicketStyle.text &&
      !stations.contains(OrderPrintStation.cashier)) {
    return null;
  }
  return buildKitchenCombinedTicketLines(
    order: order,
    tenantName: tenantName,
    paper: settings.paper,
    stations: stations,
    printedAt: printedAt,
    categoryNames: categoryNames,
  );
}

/// Categoria de cada produto do pedido (id -> nome), para o título no cupom.
/// Nunca lança: sem catálogo legível devolve vazio e o cupom sai sem título.
Future<Map<String, String>> _categoryNamesFor(SambaOrder order) {
  final ids = <String>{
    for (final item in order.items)
      if (item.catalogProductId != null) item.catalogProductId!,
  };
  return catalogCategoryLookup.categoryNamesFor(ids);
}

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tenantsAsync = ref.watch(tenantControllerProvider);
    final tenants = tenantsAsync.valueOrNull;
    final showStats =
        tenants != null && tenants.anyCan(TenantFeature.dashboardStats);
    final summary = showStats
        ? ref.watch(dashboardSummaryProvider)
        : const AsyncValue<DashboardSummary>.loading();
    final user = SupabaseService.instance.currentUser;
    final metadata = user?.userMetadata ?? const <String, dynamic>{};
    final displayName = (metadata['name'] as String?)?.trim();
    final profileType = metadata['profile_type'] as String? ?? 'venue';
    final profile = _DashboardProfile.fromValue(profileType);
    final firstName = displayName == null || displayName.isEmpty
        ? 'por aqui'
        : displayName.split(' ').first;

    return Scaffold(
      appBar: AppBar(
        title: const _BrandMark(),
        actions: [
          if (ref.watch(isPlatformAdminProvider).valueOrNull == true)
            IconButton(
              tooltip: 'Painel do Admin Geral',
              onPressed: () => context.push('/platform-admin'),
              icon: const Icon(Icons.admin_panel_settings_outlined),
            ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: IconButton(
              tooltip: 'Sair',
              onPressed: () => _signOut(context),
              icon: const Icon(Icons.logout_rounded),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth >= 1024
                ? AppSpacing.pageHorizontalDesktop
                : constraints.maxWidth >= 600
                    ? AppSpacing.pageHorizontalTablet
                    : AppSpacing.pageHorizontalMobile;

            return RefreshIndicator(
              onRefresh: () async {
                if (!showStats) return;
                ref.invalidate(dashboardSummaryProvider);
                await ref.read(dashboardSummaryProvider.future).catchError(
                      (_) => const DashboardSummary(
                          activeEvents: 0, ticketsSold: 0, receivableCents: 0),
                    );
              },
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                AppSpacing.lg,
                horizontalPadding,
                AppSpacing.section,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.contentMaxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildWelcome(firstName, profile),
                      const SizedBox(height: AppSpacing.lg),
                      if (tenants == null)
                        _buildAccessState(ref, tenantsAsync)
                      else if (tenants.isEmpty)
                        const _SectionMessage(
                          message: 'Nenhuma organização ativa.',
                        )
                      else ...[
                        if (tenants.anyCan(TenantFeature.createEvent)) ...[
                          _buildHighlight(context, profile),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        if (showStats) ...[
                          _buildStats(
                            constraints.maxWidth,
                            summary,
                            showReceivable:
                                tenants.anyCan(TenantFeature.payments),
                          ),
                          const SizedBox(height: AppSpacing.section),
                        ],
                        if (tenants.anyCan(TenantFeature.onSiteOrders) &&
                            (profile.usesVenuePanel ||
                                !tenants.hasFullDashboard)) ...[
                          const _OnSiteOrdersSection(),
                          const SizedBox(height: AppSpacing.section),
                        ],
                        _buildQuickActions(context, profile, tenants),
                      ],
                    ],
                  ),
                ),
              ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWelcome(String firstName, _DashboardProfile profile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          profile.eyebrow,
          style: AppTypography.textTheme.labelSmall?.copyWith(
            color: AppColors.orange,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        FixedTextScale(
          child: Text(
            'Bom te ver, $firstName.',
            style: AppTypography.textTheme.displaySmall,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          profile.subtitle,
          style: AppTypography.textTheme.bodyLarge?.copyWith(
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }

  /// Enquanto as organizações (e os papéis) não carregam, nada de gestão é
  /// exibido: sem papel conhecido, sem atalhos.
  Widget _buildAccessState(
    WidgetRef ref,
    AsyncValue<List<Tenant>> tenantsAsync,
  ) {
    if (tenantsAsync.hasError) {
      return _SectionMessage(
        message: 'Não foi possível carregar suas organizações.',
        actionLabel: 'Tentar novamente',
        onAction: () => ref.read(tenantControllerProvider.notifier).refresh(),
      );
    }
    return const _SectionLoading();
  }

  Widget _buildHighlight(
    BuildContext context,
    _DashboardProfile profile,
  ) {
    return AppCard(
      padding: EdgeInsets.zero,
      backgroundColor: AppColors.wineDeep,
      borderColor: AppColors.wineDeep,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.wineDeep, AppColors.wine],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              profile.highlightEyebrow,
              style: AppTypography.textTheme.labelSmall?.copyWith(
                color: AppColors.gold,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              profile.highlightTitle,
              style: AppTypography.textTheme.headlineMedium?.copyWith(
                color: AppColors.white,
                height: 1.05,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              profile.highlightDescription,
              style: AppTypography.textTheme.bodyMedium?.copyWith(
                color: AppColors.darkMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: profile.primaryAction,
              variant: AppButtonVariant.primary,
              leading: const Icon(Icons.add_rounded),
              onPressed: () => context.push('/events/new?profile=${profile.routeValue}'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStats(
    double screenWidth,
    AsyncValue<DashboardSummary> summary, {
    required bool showReceivable,
  }) {
    final data = summary.valueOrNull;
    final stats = <_StatData>[
      _StatData(data == null ? '—' : '${data.activeEvents}', 'Eventos ativos',
          Icons.event_note_rounded),
      _StatData(data == null ? '—' : '${data.ticketsSold}',
          'Ingressos vendidos (todos os eventos)',
          Icons.confirmation_number_outlined),
      if (showReceivable)
        _StatData(data == null ? '—' : _formatCents(data.receivableCents),
            'A receber', Icons.account_balance_wallet_outlined),
    ];

    final cards = stats.map(_buildStatCard).toList(growable: false);
    if (screenWidth < 600) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < cards.length; index++) ...[
            cards[index],
            if (index < cards.length - 1)
              const SizedBox(height: AppSpacing.sm),
          ],
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < cards.length; index++) ...[
            Flexible(child: cards[index]),
            if (index < cards.length - 1)
              const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  String _formatCents(int cents) {
    final reais = (cents ~/ 100).toString();
    final grouped = reais.replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return 'R\$ $grouped,${(cents % 100).toString().padLeft(2, '0')}';
  }

  Widget _buildStatCard(_StatData stat) {
    return FixedTextScale(
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(stat.icon, color: AppColors.wine, size: 22),
            const SizedBox(height: AppSpacing.md),
            Text(stat.value, style: AppTypography.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(stat.label, style: AppTypography.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions(
    BuildContext context,
    _DashboardProfile profile,
    List<Tenant> tenants,
  ) {
    final actions = profile.actions
        .where((action) => _canShowAction(action, tenants))
        .toList(growable: false);
    if (actions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Acesso rápido', style: AppTypography.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760 ? 2 : 1;
            final width = columns == 2
                ? (constraints.maxWidth - AppSpacing.sm) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: actions
                  .map(
                    (action) => SizedBox(
                      width: width,
                      child: _actionCard(context, action, profile),
                    ),
                  )
                  .toList(growable: false),
            );
          },
        ),
      ],
    );
  }

  /// Função exigida por cada atalho do "Acesso rápido". `null` = atalho sem
  /// função específica (só gestores). Título fora do mapa também só aparece
  /// para gestores.
  static const Map<String, TenantFeature?> _actionFeatures = {
    'Produções': TenantFeature.createEvent,
    'Agenda': TenantFeature.createEvent,
    'Campanhas': TenantFeature.campaigns,
    'Eventos': TenantFeature.events,
    'Catálogo': TenantFeature.catalog,
    'Bar & QR Codes': TenantFeature.barAdmin,
    'Avaliações': TenantFeature.reviews,
    'Check-in': TenantFeature.checkin,
    'Ingressos': TenantFeature.tickets,
    'Pedidos': TenantFeature.orders,
    'Pagamentos': TenantFeature.payments,
    'Notificações': TenantFeature.notifications,
    'Grupos': TenantFeature.groups,
    'Contratos': TenantFeature.contracts,
    'Relatórios': TenantFeature.reports,
    'Repasses': TenantFeature.settlements,
    'Membros': TenantFeature.members,
    'Configurações': TenantFeature.settings,
    'Termos & Suporte': null,
  };

  bool _canShowAction(_DashboardAction action, List<Tenant> tenants) {
    final feature = _actionFeatures[action.title];
    if (feature == null) return tenants.hasFullDashboard;
    return tenants.anyCan(feature);
  }

  Widget _actionCard(BuildContext context, _DashboardAction action, _DashboardProfile profile) {
    return AppCard(
      onTap: () {
        if (action.title == 'Produções' || action.title == 'Agenda') {
          context.push('/events/new?profile=${profile.routeValue}');
        } else if (action.title == 'Campanhas') {
          context.push('/tenants?target=campaigns');
        } else if (action.title == 'Check-in') {
          context.push('/tenants?target=checkin');
        } else if (action.title == 'Catálogo') {
          context.push('/tenants?target=catalog');
        } else if (action.title == 'Bar & QR Codes') {
          context.push('/tenants?target=bar-admin');
        } else if (action.title == 'Avaliações') {
          context.push('/tenants?target=reviews');
        } else if (action.title == 'Grupos') {
          context.push('/tenants?target=groups');
        } else if (action.title == 'Relatórios') {
          context.push('/tenants?target=reports');
        } else if (action.title == 'Contratos') {
          context.push('/tenants?target=contracts');
        } else if (action.title == 'Repasses') {
          context.push('/tenants?target=settlements');
        } else if (action.title == 'Membros') {
          context.push('/tenants?target=members');
        } else if (action.title == 'Configurações') {
          context.push('/tenants?target=settings');
        } else if (action.title == 'Eventos') {
          context.push('/tenants?target=events');
        } else if (action.title == 'Ingressos') {
          context.push('/tenants?target=tickets');
        } else if (action.title == 'Pedidos') {
          context.push('/tenants?target=orders');
        } else if (action.title == 'Pagamentos') {
          context.push('/tenants?target=payments');
        } else if (action.title == 'Notificações') {
          context.push('/tenants?target=notifications');
        } else if (action.title == 'Termos & Suporte') {
          context.push('/termos-suporte');
        } else {
          _showComingSoon(context, action.title);
        }
      },
      semanticLabel: 'Abrir ${action.title}',
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.peach,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(action.icon, color: AppColors.wine, size: 21),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(action.title, style: AppTypography.textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(action.subtitle, style: AppTypography.textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    await SupabaseService.instance.signOut();
    if (context.mounted) context.go('/auth');
  }

  void _showComingSoon(BuildContext context, String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$feature estará disponível em breve.')),
    );
  }
}

class _OnSiteEntry {
  const _OnSiteEntry({
    required this.tenantId,
    required this.tenantName,
    required this.order,
    required this.highlighted,
  });

  final String tenantId;
  final String tenantName;
  final SambaOrder order;
  final bool highlighted;
}

class _TabEntry {
  const _TabEntry({
    required this.tenantId,
    required this.tenantName,
    required this.tab,
    required this.state,
  });

  final String tenantId;
  final String tenantName;
  final BarTabInfo tab;
  final DashboardOrdersState state;
}

/// Pedidos de mesa (channel = 'on_site') de todas as organizações ativas do
/// usuário, com alerta sonoro em novo INSERT. O som nunca toca no build():
/// apenas no ref.listen, quando surge um NewOrderAlert novo.
class _OnSiteOrdersSection extends ConsumerWidget {
  const _OnSiteOrdersSection();

  static const int _maxVisibleOrders = 10;

  /// Na abertura, só imprime pedidos aceitos (confirmados ou pagos) há menos
  /// que isto e ainda não impressos.
  static const Duration _catchUpWindow = Duration(minutes: 15);

  // Fallback quando o pedido não traz point_label em metadata (QR sem ponto).
  static const String _unknownTable = 'Mesa não identificada';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tenantsAsync = ref.watch(tenantControllerProvider);
    // Só organizações em que o usuário pode ver pedidos de mesa: nenhuma
    // assinatura Realtime é aberta nas demais.
    final tenants = (tenantsAsync.valueOrNull ?? const <Tenant>[])
        .withAccess(TenantFeature.onSiteOrders);
    final soundEnabled = ref.watch(orderSoundEnabledProvider);
    final printSettings = ref.watch(kitchenPrintSettingsProvider);
    final barAdminIds = {
      for (final tenant in (tenantsAsync.valueOrNull ?? const <Tenant>[])
          .withAccess(TenantFeature.barAdmin))
        tenant.id,
    };
    final serviceTenants = [
      for (final tenant in tenants)
        if (barAdminIds.contains(tenant.id)) tenant,
    ];

    final entries = <_OnSiteEntry>[];
    final tabEntries = <_TabEntry>[];
    final failedIds = <String>[];
    final realtimeFailedIds = <String>[];
    var loadingCount = 0;

    for (final tenant in tenants) {
      final provider = dashboardOrdersProvider(tenant.id);
      final state = ref.watch(provider);
      ref.listen<DashboardOrdersState>(provider, (previous, next) {
        _onStateChanged(ref, tenant, previous, next);
      });

      if (state.isLoading) loadingCount++;
      if (state.error != null) failedIds.add(tenant.id);
      if (state.realtimeError != null) realtimeFailedIds.add(tenant.id);

      final activeTabIds = {for (final tab in state.tabs) tab.id};
      for (final tab in state.tabs) {
        tabEntries.add(
          _TabEntry(
            tenantId: tenant.id,
            tenantName: tenant.name,
            tab: tab,
            state: state,
          ),
        );
      }

      for (final order in state.orders) {
        // Pedido de comanda ativa aparece só dentro do card da comanda.
        if (order.isInTab && activeTabIds.contains(order.tabId)) continue;
        entries.add(
          _OnSiteEntry(
            tenantId: tenant.id,
            tenantName: tenant.name,
            order: order,
            highlighted: state.highlightedIds.contains(order.id),
          ),
        );
      }
    }

    entries.sort((a, b) => b.order.createdAt.compareTo(a.order.createdAt));
    tabEntries.sort((a, b) {
      if (a.tab.isClosing != b.tab.isClosing) return a.tab.isClosing ? -1 : 1;
      final left = a.tab.openedAt;
      final right = b.tab.openedAt;
      if (left == null && right == null) return 0;
      if (left == null) return 1;
      if (right == null) return -1;
      return left.compareTo(right);
    });
    final visible = entries.take(_maxVisibleOrders).toList(growable: false);
    final showTenant = tenants.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pedidos de mesa', style: AppTypography.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        _buildSoundControl(context, ref, soundEnabled),
        if (kitchenPrintSupported && tenants.isNotEmpty) ...[
          const LocalPrintAgentGate(),
          const SizedBox(height: AppSpacing.sm),
          _buildPrintControl(context, ref, printSettings, tenants.first.name),
        ],
        if (serviceTenants.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          for (final tenant in serviceTenants)
            _ServiceModeControl(tenant: tenant, showTenant: showTenant),
        ],
        const SizedBox(height: AppSpacing.md),
        if (tenants.isEmpty && tenantsAsync.isLoading)
          const _SectionLoading()
        else if (tenants.isEmpty && tenantsAsync.hasError)
          _SectionMessage(
            message: 'Não foi possível carregar suas organizações.',
            actionLabel: 'Tentar novamente',
            onAction: () =>
                ref.read(tenantControllerProvider.notifier).refresh(),
          )
        else if (tenants.isEmpty)
          const _SectionMessage(message: 'Nenhuma organização ativa.')
        else ...[
          if (failedIds.isNotEmpty) ...[
            _SectionMessage(
              message: 'Falha ao carregar os pedidos de mesa.',
              actionLabel: 'Tentar novamente',
              onAction: () => _retryAll(ref, failedIds),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (realtimeFailedIds.isNotEmpty) ...[
            _SectionMessage(
              message: 'Conexão em tempo real instável.',
              actionLabel: 'Reconectar',
              onAction: () => _retryAll(ref, realtimeFailedIds),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (tabEntries.isNotEmpty) ...[
            Text('Comandas abertas', style: AppTypography.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            for (final entry in tabEntries) ...[
              _buildTabCard(context, ref, entry, showTenant),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (visible.isNotEmpty) ...[
              Text('Pedidos recentes',
                  style: AppTypography.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
          if (visible.isEmpty && tabEntries.isEmpty && loadingCount > 0)
            const _SectionLoading()
          else if (visible.isEmpty && tabEntries.isEmpty && failedIds.isEmpty)
            const _SectionMessage(message: 'Nenhum pedido de mesa ainda.')
          else
            for (var index = 0; index < visible.length; index++) ...[
              _buildOrderCard(context, ref, visible[index], showTenant),
              if (index < visible.length - 1)
                const SizedBox(height: AppSpacing.sm),
            ],
        ],
      ],
    );
  }

  static void _onStateChanged(
    WidgetRef ref,
    Tenant tenant,
    DashboardOrdersState? previous,
    DashboardOrdersState next,
  ) {
    final alert = next.alert;
    if (alert != null && !identical(alert, previous?.alert)) {
      unawaited(ref.read(orderSoundServiceProvider).playNewOrder());
      // Pedido pago: imprime a comanda (se a impressão automática estiver ligada).
      // No modo on_site a comanda já saiu na confirmação; a reserva no servidor
      // evita a segunda impressão.
      if (alert.order.isPaid) {
        unawaited(_autoPrint(ref, tenant.id, tenant.name, alert.order));
      }
    }

    // Conta pedida pelo cliente: toca o som dos pedidos e avisa o atendente.
    final billAlert = next.billAlert;
    if (billAlert != null && !identical(billAlert, previous?.billAlert)) {
      unawaited(ref.read(orderSoundServiceProvider).playNewOrder());
      final alertContext = ref.context;
      if (alertContext.mounted) {
        final messenger = ScaffoldMessenger.maybeOf(alertContext);
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(
          SnackBar(
            content: Text('${_tabLabel(billAlert.tab)} pediu a conta.'),
          ),
        );
      }
    }

    // Terminou de carregar (abertura, recarga ou "Tentar novamente"): imprime o
    // que foi pago há pouco e ainda não saiu, para não perder pedido.
    if (previous != null &&
        previous.isLoading &&
        !next.isLoading &&
        next.error == null) {
      unawaited(_catchUpPrints(ref, tenant, next));
    }
  }

  /// Reserva a impressão da [station] no servidor e, se este aparelho ganhou,
  /// imprime. true = comanda enviada; false = outro aparelho
  /// já imprimiu essa estação, o pedido não tem itens dela ou o envio falhou.
  static Future<bool> _printOrder(
    WidgetRef ref,
    String tenantId,
    String tenantName,
    String orderId,
    KitchenPrintSettings settings, {
    required KitchenPrintStation station,
    required bool force,
  }) async {
    final order = await ref
        .read(dashboardOrdersProvider(tenantId).notifier)
        .claimForPrint(orderId, station: station.orderStation, force: force);
    if (order == null) return false;
    final categoryNames = await _categoryNamesFor(order);
    final printedAt = DateTime.now();
    final html = buildKitchenTicketHtml(
      order: order,
      tenantName: tenantName,
      paper: settings.paper,
      station: station.orderStation,
      style: settings.style,
      printedAt: printedAt,
      categoryNames: categoryNames,
    );
    if (html == null) return false;
    return printKitchenTicket(
      html: html,
      lines: _agentLines(
        order: order,
        tenantName: tenantName,
        settings: settings,
        stations: [station.orderStation],
        printedAt: printedAt,
        categoryNames: categoryNames,
      ),
      station: station.databaseValue,
      jobId: kitchenPrintJobId(
        orderId: orderId,
        station: station.databaseValue,
        unique: force,
      ),
      paperMm: settings.paper.paperMm,
      columns: settings.paper.columns,
      agent: ref.read(localPrintAgentStatusProvider),
    );
  }

  /// Modo "uma comanda só": reserva cada estação de [stations] no servidor
  /// (claims independentes) e imprime UM ticket com os itens das estações que
  /// este aparelho ganhou. true = comanda enviada; false = nenhuma estação foi
  /// ganha (já impressa em outro aparelho, ou sem itens) ou o envio falhou.
  static Future<bool> _printOrderCombined(
    WidgetRef ref,
    String tenantId,
    String tenantName,
    String orderId,
    KitchenPrintSettings settings, {
    required List<KitchenPrintStation> stations,
    required bool force,
  }) async {
    final notifier = ref.read(dashboardOrdersProvider(tenantId).notifier);
    SambaOrder? order;
    final claimed = <OrderPrintStation>[];
    for (final station in stations) {
      final result = await notifier.claimForPrint(
        orderId,
        station: station.orderStation,
        force: force,
      );
      if (result == null) continue;
      order = result;
      claimed.add(station.orderStation);
    }
    if (order == null) return false;
    final categoryNames = await _categoryNamesFor(order);
    final printedAt = DateTime.now();
    final html = buildKitchenCombinedTicketHtml(
      order: order,
      tenantName: tenantName,
      paper: settings.paper,
      stations: claimed,
      style: settings.style,
      printedAt: printedAt,
      categoryNames: categoryNames,
    );
    if (html == null) return false;
    // Ganhou só uma estação: imprime na impressora dela; várias: estação
    // combined (impressora da cozinha).
    final agentStation =
        claimed.length == 1 ? claimed.first.databaseValue : 'combined';
    return printKitchenTicket(
      html: html,
      lines: _agentLines(
        order: order,
        tenantName: tenantName,
        settings: settings,
        stations: claimed,
        printedAt: printedAt,
        categoryNames: categoryNames,
      ),
      station: agentStation,
      jobId: kitchenPrintJobId(
        orderId: orderId,
        station: agentStation,
        unique: force,
      ),
      paperMm: settings.paper.paperMm,
      columns: settings.paper.columns,
      agent: ref.read(localPrintAgentStatusProvider),
    );
  }

  static Future<void> _autoPrint(
    WidgetRef ref,
    String tenantId,
    String tenantName,
    SambaOrder order,
  ) async {
    if (!kitchenPrintSupported) return;
    final settings = ref.read(kitchenPrintSettingsProvider);
    if (!settings.loaded || !settings.autoPrint) return;
    if (settings.combined) {
      try {
        await _printOrderCombined(
          ref,
          tenantId,
          tenantName,
          order.id,
          settings,
          stations: settings.combinableStations,
          force: false,
        );
      } catch (error) {
        debugPrint(
          'dashboard orders: falha ao imprimir comanda combinada (${error.runtimeType})',
        );
      }
      if (settings.cashierEnabled) {
        try {
          await _printOrder(
            ref,
            tenantId,
            tenantName,
            order.id,
            settings,
            station: KitchenPrintStation.cashier,
            force: false,
          );
        } catch (error) {
          debugPrint(
            'dashboard orders: falha ao imprimir comanda cashier (${error.runtimeType})',
          );
        }
      }
      return;
    }
    for (final station in settings.enabledStations) {
      try {
        await _printOrder(
          ref,
          tenantId,
          tenantName,
          order.id,
          settings,
          station: station,
          force: false,
        );
      } catch (error) {
        debugPrint(
          'dashboard orders: falha ao imprimir comanda ${station.databaseValue} (${error.runtimeType})',
        );
      }
    }
  }

  static Future<void> _catchUpPrints(
    WidgetRef ref,
    Tenant tenant,
    DashboardOrdersState state,
  ) async {
    if (!kitchenPrintSupported) return;
    final cutoff = DateTime.now().subtract(_catchUpWindow);
    final stations = ref
        .read(kitchenPrintSettingsProvider)
        .enabledStations
        .map((station) => station.orderStation)
        .toList(growable: false);
    if (stations.isEmpty) return;
    final pending = state.orders
        .where((order) =>
            order.isAccepted &&
            (order.items.isEmpty ||
                stations
                    .any((s) => order.itemsForStation(s).isNotEmpty)) &&
            !order.isDelivered &&
            (order.paidAt ?? order.createdAt).isAfter(cutoff))
        .toList()
      ..sort((a, b) => (a.paidAt ?? a.createdAt)
          .compareTo(b.paidAt ?? b.createdAt));
    for (final order in pending) {
      if (!ref.context.mounted) return;
      await _autoPrint(ref, tenant.id, tenant.name, order);
    }
  }

  Widget _buildPrintControl(
    BuildContext context,
    WidgetRef ref,
    KitchenPrintSettings settings,
    String tenantName,
  ) {
    final notifier = ref.read(kitchenPrintSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const LocalPrintAgentStatusCard(),
        Row(
          children: [
            Icon(
              Icons.print_outlined,
              size: 20,
              color: settings.autoPrint ? AppColors.wine : AppColors.muted,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                settings.autoPrint
                    ? 'Comanda automática ativa neste aparelho (${settings.enabledStations.isEmpty ? 'nenhuma estação ligada' : settings.enabledStations.map((e) => e.label).join(' e ')})'
                    : 'Comanda automática desligada',
                style: AppTypography.textTheme.bodyMedium?.copyWith(
                  color: settings.autoPrint ? null : AppColors.muted,
                ),
              ),
            ),
            Switch(
              value: settings.autoPrint,
              onChanged: settings.loaded
                  ? (value) => unawaited(notifier.setAutoPrint(value))
                  : null,
            ),
          ],
        ),
        Text(
          'Estações deste computador',
          style: AppTypography.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        for (final station in KitchenPrintStation.values)
          Row(
            children: [
              Switch(
                value: settings.isEnabled(station),
                onChanged: settings.loaded
                    ? (value) => unawaited(
                          notifier.setStationEnabled(station, value),
                        )
                    : null,
              ),
              Expanded(
                child: Text(
                  station.label,
                  style: AppTypography.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        if (settings.stations.length > 1)
          Row(
            children: [
              Switch(
                value: settings.combine,
                onChanged: settings.loaded
                    ? (value) => unawaited(notifier.setCombine(value))
                    : null,
              ),
              Expanded(
                child: Text(
                  'Juntar em uma comanda (um só papel, com seções Cozinha e Copa)',
                  style: AppTypography.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        Text(
          'Este computador imprime somente os itens das estações ligadas. Com a impressora local conectada, cada estação sai na sua impressora a partir deste mesmo painel. Sem ela, use dois atalhos do navegador (um por estação).',
          style: AppTypography.textTheme.bodySmall?.copyWith(
            color: AppColors.muted,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<KitchenPaperWidth>(
              showSelectedIcon: false,
              segments: [
                for (final paper in KitchenPaperWidth.values)
                  ButtonSegment<KitchenPaperWidth>(
                    value: paper,
                    label: Text(paper.label),
                  ),
              ],
              selected: {settings.paper},
              onSelectionChanged: (selection) =>
                  unawaited(notifier.setPaper(selection.first)),
            ),
            SegmentedButton<KitchenTicketStyle>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment<KitchenTicketStyle>(
                  value: KitchenTicketStyle.text,
                  label: Text(KitchenTicketStyle.text.label),
                  tooltip: 'Colunas fixas; funciona com qualquer driver',
                ),
                ButtonSegment<KitchenTicketStyle>(
                  value: KitchenTicketStyle.graphic,
                  label: Text(KitchenTicketStyle.graphic.label),
                  tooltip: 'Fontes grandes e caixa; exige o driver do fabricante',
                ),
              ],
              selected: {settings.style},
              onSelectionChanged: (selection) =>
                  unawaited(notifier.setStyle(selection.first)),
            ),
            TextButton.icon(
              onPressed: () => _testPrint(context, ref, settings, tenantName),
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Testar impressão'),
            ),
            TextButton.icon(
              onPressed: () => _showPrintHelp(context),
              icon: const Icon(Icons.help_outline_rounded),
              label: const Text('Imprimir sem confirmar'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _testPrint(
    BuildContext context,
    WidgetRef ref,
    KitchenPrintSettings settings,
    String tenantName,
  ) async {
    final stations = settings.enabledStations;
    if (stations.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ligue ao menos uma estação para testar a impressão.'),
        ),
      );
      return;
    }
    final agent = ref.read(localPrintAgentStatusProvider);
    final useText = settings.style == KitchenTicketStyle.text;
    var allSent = true;
    if (settings.combined) {
      final orderStations = [
        for (final station in settings.combinableStations) station.orderStation,
      ];
      allSent = await printKitchenTicket(
        html: buildKitchenTestTicketHtml(
          tenantName: tenantName,
          paper: settings.paper,
          stations: orderStations,
          style: settings.style,
        ),
        lines: useText
            ? buildKitchenTestTicketLines(
                tenantName: tenantName,
                paper: settings.paper,
                stations: orderStations,
              )
            : null,
        station: 'combined',
        jobId: kitchenPrintJobId(
          orderId: 'teste',
          station: 'combined',
          unique: true,
        ),
        paperMm: settings.paper.paperMm,
        columns: settings.paper.columns,
        agent: agent,
      );
      if (settings.cashierEnabled) {
        final sent = await printKitchenTicket(
          html: buildKitchenTestTicketHtml(
            tenantName: tenantName,
            paper: settings.paper,
            station: OrderPrintStation.cashier,
            style: settings.style,
          ),
          lines: buildKitchenTestTicketLines(
            tenantName: tenantName,
            paper: settings.paper,
            station: OrderPrintStation.cashier,
          ),
          station: 'cashier',
          jobId: kitchenPrintJobId(
            orderId: 'teste',
            station: 'cashier',
            unique: true,
          ),
          paperMm: settings.paper.paperMm,
          columns: settings.paper.columns,
          agent: agent,
        );
        if (!sent) allSent = false;
      }
    } else {
      for (final station in stations) {
        final sent = await printKitchenTicket(
          html: buildKitchenTestTicketHtml(
            tenantName: tenantName,
            paper: settings.paper,
            station: station.orderStation,
            style: settings.style,
          ),
          lines: useText
              ? buildKitchenTestTicketLines(
                  tenantName: tenantName,
                  paper: settings.paper,
                  station: station.orderStation,
                )
              : null,
          station: station.databaseValue,
          jobId: kitchenPrintJobId(
            orderId: 'teste',
            station: station.databaseValue,
            unique: true,
          ),
          paperMm: settings.paper.paperMm,
          columns: settings.paper.columns,
          agent: agent,
        );
        if (!sent) allSent = false;
      }
    }
    if (!context.mounted) return;

    final report = kitchenPrintReport.value;
    final fallbackUsed = report?.fallbackUsed ?? false;
    final String message;
    if (!allSent) {
      message = 'Não foi possível enviar para impressão.'
          '${report == null ? '' : ' ${report.summary}'}';
    } else if (fallbackUsed) {
      message = 'Teste enviado pelo navegador. ${report!.summary}';
    } else if (report != null && report.viaAgent) {
      message = 'Comanda de teste enviada pelo serviço local.';
    } else {
      message = 'Comanda de teste enviada para impressão.';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: !allSent || fallbackUsed ? 15 : 4),
      ),
    );
  }

  Future<void> _showPrintHelp(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Imprimir sem confirmar'),
        content: const Text(
          'Recomendado: use o botão "Configurar Impressão" (cartão "Impressora '
          'local"). O serviço local escolhe a impressora certa de cada estação '
          '(cozinha e copa) e mantém o corte automático do papel.\n\n'
          'Alternativa, só com o navegador (imprime sempre na impressora padrão '
          'do Windows):\n'
          '1. Defina a impressora térmica como padrão do Windows.\n'
          '2. Crie um atalho do Google Chrome e, em "Destino", acrescente ao final: --kiosk-printing\n'
          '3. Abra o Dashboard por esse atalho e ligue "Comanda automática".\n\n'
          'Sem nada disso o navegador mostra a janela de impressão a cada comanda. '
          'No Android o sistema sempre mostra essa janela.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  void _retryAll(WidgetRef ref, List<String> tenantIds) {
    for (final id in tenantIds) {
      unawaited(ref.read(dashboardOrdersProvider(id).notifier).retry());
    }
  }

  Future<void> _enableSound(BuildContext context, WidgetRef ref) async {
    final enabled = await ref.read(orderSoundServiceProvider).enable();
    if (enabled) {
      ref.read(orderSoundEnabledProvider.notifier).state = true;
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Não foi possível ativar o som. Verifique as permissões do navegador.',
        ),
      ),
    );
  }

  Widget _buildSoundControl(
    BuildContext context,
    WidgetRef ref,
    bool soundEnabled,
  ) {
    if (soundEnabled) {
      return Row(
        children: [
          const Icon(Icons.volume_up_rounded, color: AppColors.wine, size: 20),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Som dos pedidos ativo',
              style: AppTypography.textTheme.bodyMedium,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.volume_off_rounded,
                color: AppColors.muted, size: 20),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Som dos pedidos inativo',
                style: AppTypography.textTheme.bodyMedium?.copyWith(
                  color: AppColors.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(
            label: 'Ativar som dos pedidos',
            variant: AppButtonVariant.primary,
            leading: const Icon(Icons.volume_up_rounded),
            onPressed: () => _enableSound(context, ref),
          ),
        ),
      ],
    );
  }

  static Future<void> _openOrderSheet(
    BuildContext context,
    _OnSiteEntry entry,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _OrderDetailSheet(
        tenantId: entry.tenantId,
        tenantName: entry.tenantName,
        orderId: entry.order.id,
        tableLabel: _tableLabel(entry.order),
      ),
    );
  }

  Widget _buildOrderCard(
    BuildContext context,
    WidgetRef ref,
    _OnSiteEntry entry,
    bool showTenant,
  ) {
    final order = entry.order;
    final customerName = _customerName(order);
    final pickupCode = order.pickupCode;
    final amount = _formatAmount(order.grossAmount);
    final awaitsPayment = _awaitsPayment(order);
    final printSettings = ref.watch(kitchenPrintSettingsProvider);
    final details = <String>[
      if (pickupCode != null && pickupCode.isNotEmpty)
        'Retirada $pickupCode',
      _formatOrderTime(order.createdAt),
      if (printSettings.enabledStations
          .any((station) => _stationPrintedAt(order, station) != null))
        'Impressa',
      if (order.isInTab) 'Comanda',
      if (showTenant) entry.tenantName,
    ];

    final content = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: AppColors.peach,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.table_restaurant_outlined,
            color: AppColors.wine,
            size: 21,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (entry.highlighted) ...[
                Text(
                  _highlightLabel('${order.status}'),
                  style: AppTypography.textTheme.labelSmall?.copyWith(
                    color: AppColors.orange,
                  ),
                ),
                const SizedBox(height: 3),
              ],
              Text(_tableLabel(order), style: AppTypography.textTheme.titleSmall),
              if (customerName != null) ...[
                const SizedBox(height: 3),
                Text(
                  customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 3),
              Text(
                details.join(' · '),
                style: AppTypography.textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _stageLabel(order),
              style: AppTypography.textTheme.labelSmall?.copyWith(
                color: _stageColor(order),
              ),
            ),
            if (amount != null) ...[
              const SizedBox(height: 3),
              if (awaitsPayment)
                Text(
                  'A RECEBER',
                  style: AppTypography.textTheme.labelSmall?.copyWith(
                    color: AppColors.muted,
                  ),
                ),
              Text(
                amount,
                style: awaitsPayment
                    ? AppTypography.textTheme.titleLarge?.copyWith(
                        color: AppColors.wine,
                        fontWeight: FontWeight.w800,
                      )
                    : AppTypography.textTheme.titleSmall,
              ),
            ],
          ],
        ),
      ],
    );

    final canConfirm = order.isPendingConfirmation;
    final canMarkPaid =
        order.isConfirmed && !order.isDelivered && !order.isInTab;
    final canDeliverTab =
        order.isInTab && order.isAccepted && !order.isDelivered;
    final canMarkReady = order.isAccepted &&
        !order.isDelivered &&
        !(order.isInTab && order.isReady);
    final busy = ref.watch(
      dashboardOrdersProvider(entry.tenantId)
          .select((state) => state.busyIds.contains(order.id)),
    );
    final actions = <Widget>[
      if (canConfirm)
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _runConfirm(
                      context,
                      ref,
                      entry.tenantId,
                      entry.tenantName,
                      order,
                    ),
                  ),
          icon: _actionIcon(busy, Icons.check_rounded),
          label: const Text('Confirmar pedido'),
        ),
      if (canMarkPaid)
        FilledButton.tonalIcon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _runMarkPaid(context, ref, entry.tenantId, order),
                  ),
          icon: _actionIcon(busy, Icons.payments_outlined),
          label: const Text('Marcar como pago'),
        ),
      if (canMarkReady)
        FilledButton.tonalIcon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _sendReady(context, ref, entry.tenantId, order),
                  ),
          icon: _actionIcon(
            busy,
            order.isReady
                ? Icons.chat_rounded
                : Icons.check_circle_outline_rounded,
          ),
          label: Text(
            order.isReady ? 'Reenviar no WhatsApp' : 'Pedido pronto',
          ),
        ),
      if (canDeliverTab)
        FilledButton.tonalIcon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _runDelivered(context, ref, entry.tenantId, order),
                  ),
          icon: _actionIcon(busy, Icons.done_all_rounded),
          label: const Text('Entregue'),
        ),
    ];
    final body = actions.isEmpty
        ? content
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              content,
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.end,
                  children: actions,
                ),
              ),
            ],
          );

    void open() {
      if (entry.highlighted) {
        ref
            .read(dashboardOrdersProvider(entry.tenantId).notifier)
            .dismissHighlight(order.id);
      }
      unawaited(_openOrderSheet(context, entry));
    }

    if (!entry.highlighted) {
      return AppCard(
        onTap: open,
        semanticLabel: 'Abrir pedido',
        child: body,
      );
    }
    return AppCard(
      backgroundColor: AppColors.peach,
      borderColor: AppColors.orange,
      onTap: open,
      semanticLabel: 'Abrir pedido novo',
      child: body,
    );
  }

  /// Nome da mesa da comanda; "Mesa não identificada" quando vazio.
  static String _tabLabel(BarTabInfo tab) {
    final label = tab.pointLabel.trim();
    return label.isEmpty ? _unknownTable : label;
  }

  /// "Entregue": o atendente entrega o pedido da comanda na mesa (sem QR).
  static Future<void> _runDelivered(
    BuildContext context,
    WidgetRef ref,
    String tenantId,
    SambaOrder order,
  ) async {
    final error = await ref
        .read(dashboardOrdersProvider(tenantId).notifier)
        .markDelivered(order.id);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(error ?? 'Pedido entregue.')),
    );
  }

  /// "Marcar comanda como paga": confirma, paga todos os pedidos de uma vez e
  /// encerra a comanda. O próximo pedido da mesa abre uma comanda nova.
  static Future<void> _runPayTab(
    BuildContext context,
    WidgetRef ref,
    String tenantId,
    BarTabInfo tab,
    int totalCents,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Marcar comanda como paga?'),
        content: Text(
          '${_tabLabel(tab)} · ${_formatCents(totalCents)}\n\n'
          'Todos os pedidos serão marcados como pagos e a comanda será '
          'encerrada. O próximo pedido desta mesa abrirá uma comanda nova.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Marcar como paga'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final error = await ref
        .read(dashboardOrdersProvider(tenantId).notifier)
        .payTab(tab.id);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(error ?? 'Comanda paga.')),
    );
  }

  /// Card da comanda: total a receber, pedidos da mesa e pagamento da comanda.
  Widget _buildTabCard(
    BuildContext context,
    WidgetRef ref,
    _TabEntry entry,
    bool showTenant,
  ) {
    final tab = entry.tab;
    final state = entry.state;
    final orders = state.ordersOfTab(tab.id).reversed.toList(growable: false);
    final totalCents = state.tabTotalCents(tab.id);
    final pendingCount = orders.where((o) => o.isPendingConfirmation).length;
    final busy = state.busyTabIds.contains(tab.id);
    final highlighted = orders.any((o) => state.highlightedIds.contains(o.id));
    final closing = tab.isClosing;
    final attention = closing || highlighted;
    final openedAt = tab.openedAt;
    final closingAt = tab.closingRequestedAt;
    final details = <String>[
      if (openedAt != null) 'Aberta às ${_formatOrderTime(openedAt)}',
      if (closing && closingAt != null)
        'Conta pedida às ${_formatOrderTime(closingAt)}',
      if (showTenant) entry.tenantName,
    ];
    final canPay = !busy && pendingCount == 0;
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: attention ? AppColors.peach : theme.colorScheme.surface,
        border: Border.all(
          color: attention ? AppColors.orange : theme.dividerColor,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.peach,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.wine,
                  size: 21,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      closing ? 'CONTA PEDIDA' : 'COMANDA ABERTA',
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        color: closing ? AppColors.orange : AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _tabLabel(tab),
                      style: AppTypography.textTheme.titleSmall,
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        details.join(' · '),
                        style: AppTypography.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'A RECEBER',
                    style: AppTypography.textTheme.labelSmall?.copyWith(
                      color: AppColors.muted,
                    ),
                  ),
                  Text(
                    _formatCents(totalCents),
                    style: AppTypography.textTheme.titleLarge?.copyWith(
                      color: AppColors.wine,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (orders.isNotEmpty) ...[
            const Divider(height: AppSpacing.md),
            for (var index = 0; index < orders.length; index++) ...[
              _buildTabOrderRow(context, ref, entry, orders[index]),
              if (index < orders.length - 1) const Divider(height: 1),
            ],
          ],
          if (pendingCount > 0) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              pendingCount == 1
                  ? '1 pedido aguardando confirmação. Confirme para poder pagar a comanda.'
                  : '$pendingCount pedidos aguardando confirmação. Confirme para poder pagar a comanda.',
              style: AppTypography.textTheme.bodyMedium?.copyWith(
                color: AppColors.orange,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: canPay
                ? () => unawaited(
                      _runPayTab(context, ref, entry.tenantId, tab, totalCents),
                    )
                : null,
            icon: _actionIcon(busy, Icons.payments_outlined),
            label: const Text('Marcar comanda como paga'),
          ),
        ],
      ),
    );
  }

  /// Pedido dentro do card da comanda; toque abre o sheet do pedido.
  Widget _buildTabOrderRow(
    BuildContext context,
    WidgetRef ref,
    _TabEntry entry,
    SambaOrder order,
  ) {
    final state = entry.state;
    final highlighted = state.highlightedIds.contains(order.id);
    final busy = state.busyIds.contains(order.id);
    final customerName = _customerName(order);
    final amount = _formatAmount(order.grossAmount);
    final items = order.items
        .map((item) => '${item.quantity}× ${item.productName}')
        .join(', ');
    final canConfirm = order.isPendingConfirmation;
    final canMarkReady = order.isAccepted &&
        !order.isDelivered &&
        !(order.isInTab && order.isReady);
    final canDeliver = order.isAccepted && !order.isDelivered;

    void open() {
      if (highlighted) {
        ref
            .read(dashboardOrdersProvider(entry.tenantId).notifier)
            .dismissHighlight(order.id);
      }
      unawaited(
        _openOrderSheet(
          context,
          _OnSiteEntry(
            tenantId: entry.tenantId,
            tenantName: entry.tenantName,
            order: order,
            highlighted: highlighted,
          ),
        ),
      );
    }

    final actions = <Widget>[
      if (canConfirm)
        FilledButton.icon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _runConfirm(
                      context,
                      ref,
                      entry.tenantId,
                      entry.tenantName,
                      order,
                    ),
                  ),
          icon: _actionIcon(busy, Icons.check_rounded),
          label: const Text('Confirmar pedido'),
        ),
      if (canMarkReady)
        FilledButton.tonalIcon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _sendReady(context, ref, entry.tenantId, order),
                  ),
          icon: _actionIcon(
            busy,
            order.isReady
                ? Icons.chat_rounded
                : Icons.check_circle_outline_rounded,
          ),
          label: Text(
            order.isReady ? 'Reenviar no WhatsApp' : 'Pedido pronto',
          ),
        ),
      if (canDeliver)
        FilledButton.tonalIcon(
          onPressed: busy
              ? null
              : () => unawaited(
                    _runDelivered(context, ref, entry.tenantId, order),
                  ),
          icon: _actionIcon(busy, Icons.done_all_rounded),
          label: const Text('Entregue'),
        ),
    ];

    return InkWell(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (highlighted) ...[
                        Text(
                          _highlightLabel(order.status),
                          style: AppTypography.textTheme.labelSmall?.copyWith(
                            color: AppColors.orange,
                          ),
                        ),
                        const SizedBox(height: 3),
                      ],
                      Text(
                        [
                          _formatOrderTime(order.createdAt),
                          if (customerName != null) customerName,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.textTheme.titleSmall,
                      ),
                      if (items.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          items,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      _stageLabel(order),
                      style: AppTypography.textTheme.labelSmall?.copyWith(
                        color: _stageColor(order),
                      ),
                    ),
                    if (amount != null) ...[
                      const SizedBox(height: 3),
                      Text(amount, style: AppTypography.textTheme.titleSmall),
                    ],
                  ],
                ),
              ],
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.end,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Pedido do modo on_site que a casa ainda vai receber no balcão.
  static bool _awaitsPayment(SambaOrder order) =>
      !order.isInTab &&
      order.isPayOnSite &&
      (order.isPendingConfirmation || order.isConfirmed) &&
      !order.isDelivered;

  /// Ícone de botão de ação: spinner enquanto o pedido está ocupado.
  static Widget _actionIcon(bool busy, IconData icon) {
    if (busy) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    return Icon(icon);
  }

  /// "Confirmar pedido": a casa aceita o pedido enviado sem pagamento e, com a
  /// comanda automática ligada, a comanda sai agora para a cozinha.
  static Future<void> _runConfirm(
    BuildContext context,
    WidgetRef ref,
    String tenantId,
    String tenantName,
    SambaOrder order,
  ) async {
    final error = await ref
        .read(dashboardOrdersProvider(tenantId).notifier)
        .confirmOrder(order.id);
    if (!context.mounted) return;
    if (error == null) {
      unawaited(_autoPrint(ref, tenantId, tenantName, order));
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(error ?? 'Pedido confirmado.')),
    );
  }

  /// "Marcar como pago": o atendente registra o recebimento no balcão.
  static Future<void> _runMarkPaid(
    BuildContext context,
    WidgetRef ref,
    String tenantId,
    SambaOrder order,
  ) async {
    final error = await ref
        .read(dashboardOrdersProvider(tenantId).notifier)
        .markPaid(order.id);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(error ?? 'Pagamento registrado.')),
    );
  }

  /// "Pedido pronto". No Balcão: abre o WhatsApp com a mensagem pronta para o
  /// cliente (wa.me, sem API) e marca o pedido como pronto. O WhatsApp abre
  /// ANTES de qualquer await, para o navegador não bloquear a nova aba. Pedido
  /// já pronto só reenvia a mensagem. Na comanda (pedido com comanda): só marca
  /// como pronto, sem mensagem, pois o atendente leva o pedido até a mesa.
  static Future<void> _sendReady(
    BuildContext context,
    WidgetRef ref,
    String tenantId,
    SambaOrder order,
  ) async {
    if (order.isInTab) {
      if (!order.isReady) {
        await _runReadyAction(context, ref, tenantId, order.id,
            markReady: true);
      }
      return;
    }

    final tenants = ref.read(tenantControllerProvider).valueOrNull ?? const [];
    final slug = tenants.where((t) => t.id == tenantId).firstOrNull?.slug ?? '';
    final uri = slug.isEmpty
        ? null
        : orderReadyWhatsappUri(
            order: order,
            tenantSlug: slug,
            publicBaseUrl: AppConfig.fromEnvironment().publicBaseUrl,
          );

    if (uri != null) {
      unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));
      if (!order.isReady) {
        await _runReadyAction(context, ref, tenantId, order.id, markReady: true);
      }
      return;
    }

    // Telefone inválido (ou organização sem slug): marca como pronto e avisa.
    final messenger = ScaffoldMessenger.of(context);
    String? error;
    if (!order.isReady) {
      error = await ref
          .read(dashboardOrdersProvider(tenantId).notifier)
          .markReady(order.id);
    }
    if (!context.mounted) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ??
              'Telefone do cliente inválido: WhatsApp não enviado.'
                  '${order.isReady ? '' : ' O pedido foi marcado como pronto.'}',
        ),
      ),
    );
  }

  /// Marca/desfaz "pronto" e mostra o resultado em SnackBar.
  static Future<void> _runReadyAction(
    BuildContext context,
    WidgetRef ref,
    String tenantId,
    String orderId, {
    required bool markReady,
  }) async {
    final notifier = ref.read(dashboardOrdersProvider(tenantId).notifier);
    final error = markReady
        ? await notifier.markReady(orderId)
        : await notifier.clearReady(orderId);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (markReady
                  ? 'Pedido marcado como pronto.'
                  : 'Pedido voltou para o preparo.'),
        ),
      ),
    );
  }

  /// Etapa do pedido do bar: Em preparo, Pronto ou Entregue (confirmado ou
  /// pago); fora disso, o status do pedido.
  static String _stageLabel(SambaOrder order) {
    if (order.isDelivered) return 'Entregue';
    if (order.isAccepted) return order.isReady ? 'Pronto' : 'Em preparo';
    return _statusLabel('${order.status}');
  }

  static Color? _stageColor(SambaOrder order) {
    if (order.isDelivered) return AppColors.muted;
    if (order.isPendingConfirmation) return AppColors.orange;
    if (!order.isAccepted) return null;
    return order.isReady ? AppColors.success : AppColors.orange;
  }

  static String _tableLabel(SambaOrder order) {
    final label = order.metadata['point_label'];
    if (label is String && label.trim().isNotEmpty) return label.trim();
    return _unknownTable;
  }

  /// Nome de quem fez o pedido; null quando vazio.
  static String? _customerName(SambaOrder order) {
    final Object? raw = order.customerName;
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    return null;
  }

  String _highlightLabel(String status) {
    return switch (status) {
      'paid' => 'PEDIDO PAGO',
      'pending_confirmation' => 'NOVO PEDIDO · AGUARDANDO CONFIRMAÇÃO',
      'pending' || 'processing' => 'NOVO PEDIDO · AGUARDANDO PAGAMENTO',
      _ => 'NOVO PEDIDO',
    };
  }

  /// gross_amount chega em reais (texto); null quando não for numérico.
  static String? _formatAmount(String gross) {
    final reais = double.tryParse(gross);
    if (reais == null) return null;
    return _formatCents((reais * 100).round());
  }

  static String _formatCents(int cents) {
    final grouped = (cents ~/ 100).toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
    return 'R\$ $grouped,${(cents % 100).toString().padLeft(2, '0')}';
  }

  static String _statusLabel(String status) {
    return switch (status) {
      'pending' => 'Pendente',
      'pending_confirmation' => 'Aguardando confirmação',
      'confirmed' => 'Confirmado',
      'processing' => 'Processando',
      'paid' => 'Pago',
      'cancelled' => 'Cancelado',
      'refunded' => 'Reembolsado',
      'failed' => 'Falhou',
      _ => status,
    };
  }

  static String _formatOrderTime(DateTime value) {
    final local = value.toLocal();
    final now = DateTime.now();
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    final sameDay =
        local.year == now.year && local.month == now.month && local.day == now.day;
    if (sameDay) return time;
    final date =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}';
    return '$date $time';
  }
}

class _OrderDetailSheet extends ConsumerStatefulWidget {
  const _OrderDetailSheet({
    required this.tenantId,
    required this.tenantName,
    required this.orderId,
    required this.tableLabel,
  });

  final String tenantId;
  final String tenantName;
  final String orderId;
  final String tableLabel;

  @override
  ConsumerState<_OrderDetailSheet> createState() => _OrderDetailSheetState();
}

class _OrderDetailSheetState extends ConsumerState<_OrderDetailSheet> {
  bool _printing = false;

  @override
  void initState() {
    super.initState();
    // O payload Realtime não traz itens: recarrega o pedido completo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(dashboardOrdersProvider(widget.tenantId).notifier)
            .refreshOrder(widget.orderId),
      );
    });
  }

  static String? _blockedMessage(SambaOrder order) {
    return switch (order.status) {
      'pending_confirmation' =>
        'Aguardando confirmação. Confirme o pedido para iniciar o preparo.',
      'confirmed' => order.isInTab
          ? 'Pedido da comanda. O pagamento é feito no fim, ao pagar a comanda.'
          : 'Aguardando pagamento no balcão. A entrega só é liberada após marcar como pago.',
      'pending' || 'processing' =>
        'Aguardando pagamento. A entrega só é liberada após o pagamento.',
      'cancelled' || 'failed' => 'Pedido cancelado. Não entregar.',
      'refunded' => 'Pedido reembolsado. Não entregar.',
      _ => null,
    };
  }

  static String _formatPickupCode(String code) {
    final clean = code.trim();
    if (clean.length == 6) {
      return '${clean.substring(0, 3)} ${clean.substring(3)}';
    }
    return clean;
  }

  /// Imprime (ou reimprime) a comanda deste pedido.
  Future<void> _print(SambaOrder order) async {
    if (_printing) return;
    setState(() => _printing = true);

    String? error;
    try {
      final settings = ref.read(kitchenPrintSettingsProvider);
      final enabled = settings.enabledStations;
      final targets = [
        for (final station in enabled)
          if (order.itemsForStation(station.orderStation).isNotEmpty) station,
      ];
      if (enabled.isEmpty) {
        error = 'Nenhuma estação de impressão ligada neste computador.';
      } else if (targets.isEmpty) {
        error =
            'Este pedido não tem itens para ${enabled.map((e) => e.label).join(' ou ')}.';
      } else if (settings.combined) {
        final combinable = [
          for (final station in targets)
            if (station != KitchenPrintStation.cashier) station,
        ];
        var sent = true;
        if (combinable.isNotEmpty) {
          sent = await _OnSiteOrdersSection._printOrderCombined(
            ref,
            widget.tenantId,
            widget.tenantName,
            order.id,
            settings,
            stations: combinable,
            force: true,
          );
        }
        if (targets.contains(KitchenPrintStation.cashier)) {
          final cashierSent = await _OnSiteOrdersSection._printOrder(
            ref,
            widget.tenantId,
            widget.tenantName,
            order.id,
            settings,
            station: KitchenPrintStation.cashier,
            force: true,
          );
          if (!cashierSent) sent = false;
        }
        if (!sent) error = 'Não foi possível enviar para a impressora.';
      } else {
        var failed = false;
        for (final station in targets) {
          final sent = await _OnSiteOrdersSection._printOrder(
            ref,
            widget.tenantId,
            widget.tenantName,
            order.id,
            settings,
            station: station,
            force: true,
          );
          if (!sent) failed = true;
        }
        if (failed) error = 'Não foi possível enviar para a impressora.';
      }
    } on OrderActionException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Não foi possível imprimir. Tente novamente.';
    }

    if (!mounted) return;
    setState(() => _printing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Comanda enviada para impressão.')),
    );
  }

  void _openScanner() {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.go('/checkin/bar?tenant=${widget.tenantId}');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(dashboardOrdersProvider(widget.tenantId));
    final order =
        state.orders.where((o) => o.id == widget.orderId).firstOrNull;
    if (order == null) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: Text('Pedido não encontrado.'),
      );
    }

    final blocked = _blockedMessage(order);
    final delivered = order.isDelivered;
    final canDeliver = order.isPaid && !delivered && !order.isInTab;
    final canDeliverTab = order.isInTab && order.isAccepted && !delivered;
    final ready = order.isReady;
    final readyAt = order.readyAt;
    final canMarkReady = order.isAccepted && !delivered && !ready;
    final canNotify = order.isAccepted &&
        !delivered &&
        !(order.isInTab && ready);
    final canConfirm = order.isPendingConfirmation;
    final canMarkPaid = order.isConfirmed && !delivered && !order.isInTab;
    final awaitsPayment = _OnSiteOrdersSection._awaitsPayment(order);
    final waitingText = order.isInTab
        ? 'Entregue o pedido na mesa e marque como entregue.'
        : order.isPaid
            ? 'Aguardando o cliente mostrar o QR Code.'
            : 'Receba o pagamento e marque como pago para liberar a entrega.';
    final busy = state.busyIds.contains(order.id);
    final amount = _OnSiteOrdersSection._formatAmount(order.grossAmount);
    final customerName = _OnSiteOrdersSection._customerName(order);
    final pickupCode = order.pickupCode;
    final deliveredAt = order.deliveredAt;
    final printedByStation = <KitchenPrintStation, DateTime>{
      for (final station
          in ref.watch(kitchenPrintSettingsProvider).enabledStations)
        if (_stationPrintedAt(order, station) case final at?) station: at,
    };
    final printedAt = printedByStation.isEmpty ? null : printedByStation.values.first;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.tableLabel,
                  style: AppTypography.textTheme.headlineSmall,
                ),
              ),
              Text(
                _OnSiteOrdersSection._stageLabel(order),
                style: AppTypography.textTheme.labelSmall?.copyWith(
                  color: _OnSiteOrdersSection._stageColor(order),
                ),
              ),
            ],
          ),
          if (customerName != null) ...[
            const SizedBox(height: 3),
            Text(customerName, style: AppTypography.textTheme.titleSmall),
          ],
          const SizedBox(height: 3),
          Text(
            [
              _OnSiteOrdersSection._formatOrderTime(order.createdAt),
              if (amount != null) amount,
            ].join(' · '),
            style: AppTypography.textTheme.bodySmall,
          ),
          if (awaitsPayment && amount != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.sm,
                horizontal: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.wine),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'VALOR A RECEBER',
                    style: AppTypography.textTheme.labelSmall?.copyWith(
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    amount,
                    style: AppTypography.textTheme.headlineSmall?.copyWith(
                      fontSize: 34,
                      color: AppColors.wine,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (pickupCode != null && pickupCode.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.sm,
                horizontal: AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: AppColors.peach,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'CÓDIGO DE RETIRADA',
                    style: AppTypography.textTheme.labelSmall?.copyWith(
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatPickupCode(pickupCode),
                    style: AppTypography.textTheme.headlineSmall?.copyWith(
                      fontSize: 34,
                      letterSpacing: 4,
                      color: AppColors.wine,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (blocked != null || delivered) ...[
            const SizedBox(height: AppSpacing.md),
            _notice(
              delivered
                  ? (deliveredAt == null
                      ? 'Pedido entregue.'
                      : 'Pedido entregue · ${_OnSiteOrdersSection._formatOrderTime(deliveredAt)}')
                  : blocked!,
              delivered ? Colors.green.shade700 : AppColors.orange,
            ),
          ],
          if (ready && !delivered) ...[
            const SizedBox(height: AppSpacing.md),
            _notice(
              readyAt == null
                  ? 'Pedido pronto. $waitingText'
                  : 'Pronto desde ${_OnSiteOrdersSection._formatOrderTime(readyAt)}. $waitingText',
              Colors.green.shade700,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Text('Itens', style: AppTypography.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          if (order.items.isEmpty)
            Text(
              'Carregando itens do pedido…',
              style: AppTypography.textTheme.bodyMedium?.copyWith(
                color: AppColors.muted,
              ),
            )
          else
            for (final item in order.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Text(
                  '${item.quantity}× ${item.productName}',
                  style: AppTypography.textTheme.titleSmall,
                ),
              ),
          if (canConfirm) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy
                    ? null
                    : () => unawaited(
                          _OnSiteOrdersSection._runConfirm(
                            context,
                            ref,
                            widget.tenantId,
                            widget.tenantName,
                            order,
                          ),
                        ),
                icon: _OnSiteOrdersSection._actionIcon(
                  busy,
                  Icons.check_rounded,
                ),
                label: const Text('Confirmar pedido'),
              ),
            ),
          ],
          if (canMarkPaid) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: busy
                    ? null
                    : () => unawaited(
                          _OnSiteOrdersSection._runMarkPaid(
                            context,
                            ref,
                            widget.tenantId,
                            order,
                          ),
                        ),
                icon: _OnSiteOrdersSection._actionIcon(
                  busy,
                  Icons.payments_outlined,
                ),
                label: const Text('Marcar como pago'),
              ),
            ),
          ],
          if (canNotify) ...[
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: ready
                    ? FilledButton.styleFrom(
                        backgroundColor: AppColors.peach,
                        foregroundColor: AppColors.wine,
                      )
                    : null,
                onPressed: busy
                    ? null
                    : () => unawaited(
                          _OnSiteOrdersSection._sendReady(
                            context,
                            ref,
                            widget.tenantId,
                            order,
                          ),
                        ),
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        ready
                            ? Icons.chat_rounded
                            : Icons.check_circle_outline_rounded,
                      ),
                label: Text(
                  ready ? 'Reenviar no WhatsApp' : 'Pedido pronto',
                ),
              ),
            ),
          ],
          if (canDeliverTab) ...[
            SizedBox(height: canNotify ? AppSpacing.sm : AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: busy
                    ? null
                    : () => unawaited(
                          _OnSiteOrdersSection._runDelivered(
                            context,
                            ref,
                            widget.tenantId,
                            order,
                          ),
                        ),
                icon: _OnSiteOrdersSection._actionIcon(
                  busy,
                  Icons.done_all_rounded,
                ),
                label: const Text('Entregue'),
              ),
            ),
          ],
          if (canDeliver) ...[
            SizedBox(height: canNotify ? AppSpacing.sm : AppSpacing.md),
            SizedBox(
              width: double.infinity,
              child: canMarkReady
                  ? OutlinedButton.icon(
                      onPressed: _openScanner,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Ler código e entregar'),
                    )
                  : FilledButton.icon(
                      onPressed: _openScanner,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: const Text('Ler código e entregar'),
                    ),
            ),
          ],
          if (ready && !delivered) ...[
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: busy
                    ? null
                    : () => unawaited(
                          _OnSiteOrdersSection._runReadyAction(
                            context,
                            ref,
                            widget.tenantId,
                            order.id,
                            markReady: false,
                          ),
                        ),
                icon: const Icon(Icons.undo_rounded),
                label: const Text('Desfazer pronto'),
              ),
            ),
          ],
          if (kitchenPrintSupported && order.isAccepted) ...[
            const SizedBox(height: AppSpacing.sm),
            for (final entry in printedByStation.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  'Comanda da ${entry.key.label.toLowerCase()} impressa às ${_OnSiteOrdersSection._formatOrderTime(entry.value)}',
                  style: AppTypography.textTheme.bodySmall?.copyWith(
                    color: AppColors.muted,
                  ),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _printing ? null : () => unawaited(_print(order)),
                icon: _printing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined),
                label: Text(
                  printedAt == null ? 'Imprimir comanda' : 'Reimprimir comanda',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _notice(String message, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: AppTypography.textTheme.bodyMedium?.copyWith(color: color),
      ),
    );
  }
}

/// Interruptor do modo de atendimento da casa: balcão ou comanda na mesa.
/// Vale só para pedidos novos; comandas já abertas continuam até serem pagas.
class _ServiceModeControl extends ConsumerStatefulWidget {
  const _ServiceModeControl({required this.tenant, required this.showTenant});

  final Tenant tenant;
  final bool showTenant;

  @override
  ConsumerState<_ServiceModeControl> createState() =>
      _ServiceModeControlState();
}

class _ServiceModeControlState extends ConsumerState<_ServiceModeControl> {
  bool _busy = false;

  Future<void> _change(BarServiceMode mode) async {
    if (_busy) return;
    setState(() => _busy = true);

    String? error;
    try {
      await ref
          .read(barAdminControllerProvider(widget.tenant.id).notifier)
          .setServiceMode(mode);
    } on BarAdminException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Não foi possível alterar o atendimento. Tente novamente.';
    }

    if (!mounted) return;
    setState(() => _busy = false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (mode == BarServiceMode.tab
                  ? 'Atendimento por comanda na mesa ativado.'
                  : 'Atendimento no balcão ativado.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = barAdminControllerProvider(widget.tenant.id);
    final settings = ref.watch(provider);
    final current = settings.valueOrNull;

    if (current == null) {
      if (settings.hasError) {
        return Row(
          children: [
            Expanded(
              child: Text(
                'Não foi possível carregar o modo de atendimento.',
                style: AppTypography.textTheme.bodyMedium?.copyWith(
                  color: AppColors.muted,
                ),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(provider),
              child: const Text('Tentar novamente'),
            ),
          ],
        );
      }
      return const Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.showTenant
                ? 'Atendimento · ${widget.tenant.name}'
                : 'Atendimento',
            style: AppTypography.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          SegmentedButton<BarServiceMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment<BarServiceMode>(
                value: BarServiceMode.counter,
                label: Text('Balcão'),
              ),
              ButtonSegment<BarServiceMode>(
                value: BarServiceMode.tab,
                label: Text('Comanda na mesa'),
              ),
            ],
            selected: {current.serviceMode},
            onSelectionChanged: _busy
                ? null
                : (selection) => unawaited(_change(selection.first)),
          ),
          const SizedBox(height: 4),
          Text(
            'Vale só para pedidos novos; comandas abertas continuam até serem pagas.',
            style: AppTypography.textTheme.bodySmall?.copyWith(
              color: AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLoading extends StatelessWidget {
  const _SectionLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _SectionMessage extends StatelessWidget {
  const _SectionMessage({
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: AppTypography.textTheme.bodyMedium?.copyWith(
              color: AppColors.muted,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    );
  }
}

class _StatData {
  const _StatData(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;
}

class _DashboardAction {
  const _DashboardAction(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;
}

enum _DashboardProfile {
  venue,
  producer,
  group,
  kiosk;

  static _DashboardProfile fromValue(String value) {
    return switch (value) {
      'producer' => _DashboardProfile.producer,
      'group' => _DashboardProfile.group,
      'group_manager' => _DashboardProfile.group,
      'kiosk' => _DashboardProfile.kiosk,
      _ => _DashboardProfile.venue,
    };
  }

  /// Quiosque usa o mesmo painel da casa noturna (eventos, bar, catálogo,
  /// pedidos de mesa). Perfis que "herdam" o painel da casa ficam aqui.
  bool get usesVenuePanel =>
      this == _DashboardProfile.venue || this == _DashboardProfile.kiosk;

  /// Atalhos do painel da casa noturna (também usados pelo quiosque).
  static const List<_DashboardAction> _venueActions = [
    _DashboardAction(Icons.campaign_outlined, 'Campanhas', 'Venda pelo seu link'),
    _DashboardAction(Icons.event_outlined, 'Eventos', 'Gerencie sua agenda'),
    _DashboardAction(Icons.inventory_2_outlined, 'Catálogo', 'Gerencie produtos'),
    _DashboardAction(Icons.local_bar_outlined, 'Bar & QR Codes', 'Cardápio digital e pontos de venda'),
    _DashboardAction(Icons.star_outline_rounded, 'Avaliações', 'Veja a opinião dos clientes'),
    _DashboardAction(Icons.qr_code_scanner_rounded, 'Check-in', 'Valide ingressos'),
    _DashboardAction(Icons.confirmation_number_outlined, 'Ingressos', 'Veja os ingressos emitidos'),
    _DashboardAction(Icons.shopping_bag_outlined, 'Pedidos', 'Acompanhe suas vendas'),
    _DashboardAction(Icons.payments_outlined, 'Pagamentos', 'Confira as transações'),
    _DashboardAction(Icons.notifications_none_rounded, 'Notificações', 'Avisos da sua conta'),
    _DashboardAction(Icons.bar_chart_rounded, 'Relatórios', 'Acompanhe seus dados'),
    _DashboardAction(Icons.groups_outlined, 'Membros', 'Gerencie sua equipe'),
    _DashboardAction(Icons.settings_outlined, 'Configurações', 'Ajuste sua organização'),
    _DashboardAction(Icons.policy_outlined, 'Termos & Suporte', 'Termos e canais de suporte'),
  ];

  String get eyebrow => switch (this) {
        _DashboardProfile.venue => 'PAINEL DA CASA NOTURNA',
        _DashboardProfile.producer => 'PAINEL DA PRODUTORA',
        _DashboardProfile.group => 'PAINEL DO GRUPO DE SAMBA',
        _DashboardProfile.kiosk => 'PAINEL DO QUIOSQUE',
      };

  String get subtitle => switch (this) {
        _DashboardProfile.venue => 'Organize sua casa, seus eventos e suas vendas.',
        _DashboardProfile.producer => 'Produza eventos, conecte parceiros e acompanhe resultados.',
        _DashboardProfile.group => 'Cuide da agenda, dos contratos e das suas rodas.',
        _DashboardProfile.kiosk => 'Organize seu quiosque, seus eventos e suas vendas.',
      };

  String get highlightEyebrow => switch (this) {
        _DashboardProfile.venue => 'PRÓXIMA RODA',
        _DashboardProfile.producer => 'PRÓXIMA PRODUÇÃO',
        _DashboardProfile.group => 'PRÓXIMO SHOW',
        _DashboardProfile.kiosk => 'PRÓXIMA RODA',
      };

  String get highlightTitle => switch (this) {
        _DashboardProfile.venue => 'Seu próximo evento começa aqui.',
        _DashboardProfile.producer => 'Sua próxima produção começa aqui.',
        _DashboardProfile.group => 'Sua próxima apresentação começa aqui.',
        _DashboardProfile.kiosk => 'Seu próximo evento começa aqui.',
      };

  String get highlightDescription => switch (this) {
        _DashboardProfile.venue => 'Crie um evento e compartilhe o link da sua campanha.',
        _DashboardProfile.producer => 'Monte a produção, convide grupos e acompanhe a venda.',
        _DashboardProfile.group => 'Organize sua agenda e mantenha seus contratos em dia.',
        _DashboardProfile.kiosk => 'Crie um evento e compartilhe o link da sua campanha.',
      };

  String get primaryAction => switch (this) {
        _DashboardProfile.venue => 'Criar evento',
        _DashboardProfile.producer => 'Criar produção',
        _DashboardProfile.group => 'Adicionar apresentação',
        _DashboardProfile.kiosk => 'Criar evento',
      };

  String get routeValue => switch (this) {
        _DashboardProfile.venue => 'venue',
        _DashboardProfile.producer => 'producer',
        _DashboardProfile.group => 'group',
        _DashboardProfile.kiosk => 'kiosk',
      };

  List<_DashboardAction> get actions => switch (this) {
        _DashboardProfile.venue || _DashboardProfile.kiosk => _venueActions,
        _DashboardProfile.producer => const [
            _DashboardAction(Icons.event_outlined, 'Produções', 'Planeje seus eventos'),
            _DashboardAction(Icons.campaign_outlined, 'Campanhas', 'Venda pelo seu link'),
            _DashboardAction(Icons.event_outlined, 'Eventos', 'Gerencie sua agenda'),
            _DashboardAction(Icons.confirmation_number_outlined, 'Ingressos', 'Veja os ingressos emitidos'),
            _DashboardAction(Icons.shopping_bag_outlined, 'Pedidos', 'Acompanhe suas vendas'),
            _DashboardAction(Icons.payments_outlined, 'Pagamentos', 'Confira as transações'),
            _DashboardAction(Icons.qr_code_scanner_rounded, 'Check-in', 'Valide ingressos'),
            _DashboardAction(Icons.notifications_none_rounded, 'Notificações', 'Avisos da sua conta'),
            _DashboardAction(Icons.groups_outlined, 'Grupos', 'Conecte atrações'),
            _DashboardAction(Icons.receipt_long_outlined, 'Contratos', 'Controle acordos'),
            _DashboardAction(Icons.bar_chart_rounded, 'Relatórios', 'Acompanhe resultados'),
            _DashboardAction(Icons.groups_outlined, 'Membros', 'Gerencie sua equipe'),
            _DashboardAction(Icons.settings_outlined, 'Configurações', 'Ajuste sua organização'),
            _DashboardAction(Icons.policy_outlined, 'Termos & Suporte', 'Termos e canais de suporte'),
          ],
        _DashboardProfile.group => const [
            _DashboardAction(Icons.calendar_month_outlined, 'Agenda', 'Veja suas apresentações'),
            _DashboardAction(Icons.campaign_outlined, 'Campanhas', 'Venda pelo seu link'),
            _DashboardAction(Icons.event_outlined, 'Eventos', 'Gerencie sua agenda'),
            _DashboardAction(Icons.confirmation_number_outlined, 'Ingressos', 'Veja os ingressos emitidos'),
            _DashboardAction(Icons.shopping_bag_outlined, 'Pedidos', 'Acompanhe suas vendas'),
            _DashboardAction(Icons.payments_outlined, 'Pagamentos', 'Confira as transações'),
            _DashboardAction(Icons.qr_code_scanner_rounded, 'Check-in', 'Valide ingressos'),
            _DashboardAction(Icons.notifications_none_rounded, 'Notificações', 'Avisos da sua conta'),
            _DashboardAction(Icons.receipt_long_outlined, 'Contratos', 'Acompanhe seus acordos'),
            _DashboardAction(Icons.payments_outlined, 'Repasses', 'Acompanhe seus recebimentos'),
            _DashboardAction(Icons.groups_outlined, 'Membros', 'Gerencie seu grupo'),
            _DashboardAction(Icons.settings_outlined, 'Configurações', 'Ajuste sua organização'),
            _DashboardAction(Icons.policy_outlined, 'Termos & Suporte', 'Termos e canais de suporte'),
          ],
      };
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/icons/icon.png',
          width: 30,
          height: 30,
          fit: BoxFit.contain,
        ),
        const SizedBox(width: AppSpacing.xs),
        Text.rich(
          TextSpan(
            style: AppTypography.textTheme.titleLarge,
            children: const [
              TextSpan(text: 'Samba'),
              TextSpan(text: 'Ticket', style: TextStyle(color: AppColors.orange)),
            ],
          ),
        ),
      ],
    );
  }
}