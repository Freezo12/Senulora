# Sensora â€” Horta das Flores

Aplicativo Flutter Android para monitorar temperatura, umidade do ar e distancia ultrassonica,
com historico no Supabase, tempo real via MQTT/EMQX e estimativa de volume de reservatorio.

## Estrutura
- `sensora_app/`: aplicativo Flutter
- `docs/`: documentacao de arquitetura, onboarding e operacao (quando presente)
- `backend/` e `firmware/`: pastas futuras para codigo versionavel sem segredos

## Ambiente local
Crie `sensora_app/env/prod.json` **localmente** com somente as configuracoes publicas de compilacao.
O arquivo real nao deve ser enviado ao GitHub. Nao salve nele senhas, tokens administrativos,
chaves de Edge Functions nem a chave secreta do Supabase.

## Testes
Na pasta `sensora_app`: `flutter pub get`, `flutter analyze`, `flutter test`.

## Publicacao
A assinatura release e o envio ao Google Play requerem configuracao separada.