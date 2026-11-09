# Revisão da estrutura Flutter — Sensora (até v7.6)

## 1. Onde fica o projeto verdadeiro?

```text
sensora_flutter_starter/
  sensora_app/                  # único projeto Flutter atual
    android/
    lib/
      app/                     # tema, rotas e inicialização
      core/
        analytics/             # regras de gráfico / lacunas
        models/                # definições de device/sensor
        mqtt/                  # comunicação com EMQX
        reservoir/             # fórmulas e média de distância
        supabase/              # repositories e autenticação de dados
      features/
        auth/
        analytics/
        admin/
        devices/
        reservoir/             # formulário e painel de volume
        home/
    test/
    env/prod.json              # somente configurações públicas!
    pubspec.yaml
  docs/                        # guias oficiais
  archive/                     # backups e patches anteriores
  releases/                    # artefatos de entrega
```

Pastas `sensora_v7_5`, `sensora_v7_6_reservatorio` e similares são **aplicadores/patches**, não segundo aplicativo. Não substitua `sensora_app` por um projeto novo e não apague arquivos de plataforma para corrigir problemas de build.

## 2. O que as versões recentes adicionaram?

| Versão/fase | Mudança principal |
|---|---|
| v7.4 | `device_access`, múltiplos usuários/devices, exclusão de conta preservando hardware e histórico |
| v7.4.2 | Correção de navegação/estado após exclusão de conta |
| v7.5 | `platform_admins`, aba Administração e lacunas em gráficos |
| v7.5.1 / v7.5.2 | Limpeza de analyzer, estabilidade dos gráficos 24h/7d/30d |
| migração MQTT v7.5.3 | Prefixos com dois segmentos, Root `horta-das-flores` |
| v7.6 | `reservoir_configs`, matemática geométrica e tela Reservatório, leitura MQTT de JSON de telemetria |
| v7.6.1 | Correção de campo MQTT não utilizado no analyzer |
| v7.6.2 | Correções de textos UTF-8 e overflow no seletor Admin |
| v7.6.3 | Correção para formulário de dimensões quando teclado Android cobre campos |

**Nota:** essas são identificações dos patches internos, não numeração obrigatória do Android. O `pubspec.yaml` do computador original foi informado como `version: 1.3.0+7` e pode permanecer assim até o planejamento da v8.

## 3. Componentes essenciais

- `mqtt_service.dart`: conecta com credenciais baixadas por `mqtt-session`, assina topics `mqtt_prefix/topic_suffix`, processa números simples e, na v7.6, JSON de telemetria para `distance`.
- `sensor_detail_page.dart`: valores ao vivo, histórico, períodos e atalho (ícone de ondas/água) para a tela do reservatório quando `sensor_type=distance`.
- `reservoir_page.dart`: formulário de geometria, polling de leituras recentes e painel de litros/percentual.
- `reservoir_math.dart`: formas geométricas, média robusta e validações de distâncias.
- `reservoir_repository.dart`: leitura/salvamento de `reservoir_configs` e consulta de leituras `distance` no Supabase.
- `platform_access_repository.dart` / `admin_access_page.dart`: administração global, busca, grant/revoke.
- `history_gap_policy.dart`: lacunas temporais do histórico, sem interpolação entre períodos sem leituras.

## 4. Manutenção e política de patches

1. Faça commit/backup do `sensora_app` antes de qualquer alteração.
2. Prefira patch **cirúrgico** e com verificação de pré-condições para não sobrescrever trabalho feito manualmente.
3. Leia e escreva `.dart` explicitamente como **UTF-8**, preservando acentuação.
4. Formate os arquivos afetados com `dart format`.
5. Rode `flutter analyze` e `flutter test` no computador com Flutter.
6. Teste no Android Studio com AVD Android e `--dart-define-from-file=env/prod.json`.
7. Validar RLS/Edge Functions/ACLs em contas reais e no EMQX, não apenas no emulador.
8. Nunca distribua senhas, JWT, secrets, keystore nem `prod.json` contendo dados sensíveis.
9. Arquive o patch e registre a data; o diretório `docs/` deve refletir o **estado implantado** e separar o que ainda é planejado.

## 5. Refatorações futuras recomendadas

- Extrair desenho de gráfico, políticas de cobertura e controllers sem mudar comportamento validado de lacunas.
- Separar transporte MQTT de parsing por sensor e de cache de leitura atual.
- Criar testes de widget para teclado, dimensões e diferentes resoluções Android; testar também orientação, fontes grandes e leitores de tela.
- Centralizar mapeamentos `sensor_type` / `telemetry_key` sem aceitar campos desconhecidos silenciosamente.
- Registrar eventos de troca/calibração física de sensores, e eventualmente versão histórica de `reservoir_configs` para cálculo auditável de volume.
- Automatizar com segurança no backend as ACLs EMQX, sem expor credenciais administrativas ao aplicativo.

## 6. Publicação Android v8 — ainda pendente

Identidade proposta: **Sensora**, `applicationId` planejado `com.sensora.iot`. Ainda serão necessários package ID final, SMTP/domínio, links de privacidade/conta, ícones, splash, assinatura/keystore, `.aab`, Play Console e políticas vigentes. Não assuma que um projeto já publicado possa reduzir `versionCode`.

Leia [Checklist](RELEASE_CHECKLIST.md), [Arquitetura](ARQUITETURA.md) e [Operações](OPERACOES_MANUTENCAO_E_DIAGNOSTICO.md).
