# Senulora v8

**Aplicativo Flutter para monitoramento IoT de dispositivos ESP32**, com dados ao vivo via MQTT/EMQX Cloud, histórico no Supabase e permissões por dispositivo/sensor.

> Projeto desenvolvido no contexto **Horta das Flores**. Este repositório reúne o aplicativo Senulora; a demonstração de temperatura e umidade do ar utiliza uma ESP32 com sensor DHT11.

## Visão geral

```text
DHT11 / outros sensores → ESP32 → Wi-Fi → EMQX Cloud (MQTT/TLS)
                                          ├─→ Senulora Flutter (valores ao vivo)
                                          └─→ ação HTTP → Supabase Edge Function
                                                             ↓
                                                   PostgreSQL (histórico)
                                                             ↓
                                                   Análises no aplicativo
```

**Tecnologias:** Flutter/Dart, ESP32 (Arduino/C++), MQTT/TLS, EMQX Cloud, Supabase Auth, Edge Functions e PostgreSQL.

## Funcionalidades

- Login e recuperação de acesso por Supabase Auth.
- Visão Geral com valores recebidos por MQTT em tempo real.
- Cadastro de dispositivos e sensores, configuração de tópicos MQTT e chaves de telemetria.
- Histórico de medições com gráficos por tipo de sensor.
- Permissões de **owner** (proprietário), **manager** (gerenciamento autorizado) e **viewer** (visualização autorizada), incluindo escopos de sensores.
- Fluxos administrativos de transferência de responsabilidade e arquivamento seguro de sensores.
- Reservatório ultrassônico: cálculo sob demanda usando até **10 últimas medições persistidas** de distância; exibição de datas das leituras e aviso de dados antigos.
- Proteção no banco para armazenar, no máximo, **uma leitura por minuto UTC por dispositivo/tipo de sensor**, sem inventar medições ausentes.

## Estrutura do projeto

```text
Senulora/
├── sensora_app/                    # Aplicativo Flutter (abrir esta pasta no Android Studio)
│   ├── lib/                       # Telas, modelos, MQTT e integrações
│   ├── test/                      # Testes automatizados Flutter
│   ├── android/                   # Projeto Android gerado pelo Flutter
│   ├── env/                       # Arquivos .example; valores locais NÃO devem ser versionados
│   └── pubspec.yaml
├── docs/                           # Documentação operacional (se disponível)
└── firmware/                       # Opcional: adicione o firmware DHT11 da entrega
    └── Esp32_TempHumi/
        ├── Esp32_TempHumi.ino
        ├── secrets.h.example
        └── .gitignore
```

> A estrutura acima representa a organização recomendada. A pasta `firmware/` é fornecida separadamente no pacote da apresentação e precisa ser adicionada ao repositório caso desejado.

## Requisitos para desenvolver

- Flutter SDK e Dart compatíveis com o `pubspec.yaml` e `pubspec.lock` do projeto.
- Android Studio com plugins Flutter/Dart, Android SDK e emulador ou celular Android.
- Git e conexão de internet para autenticação, MQTT e histórico.
- Acesso autorizado às instâncias EMQX Cloud e Supabase já existentes.

## Abrir em outro computador

```powershell
git clone https://github.com/Freezo12/Senulora.git
cd Senulora/sensora_app
flutter doctor
flutter pub get
flutter analyze
flutter test
```

Abra **`Senulora/sensora_app`** no Android Studio. A URL do Supabase e as chaves públicas podem ser fornecidas via `--dart-define-from-file`.

### Configuração de ambiente

Crie localmente `sensora_app/env/prod.json` (não versione) com o conteúdo **exemplo**:

```json
{
  "SENSORA_ENV": "prod",
  "SUPABASE_URL": "https://SEU-PROJETO.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "SUA-CHAVE-PUBLICA"
}
```

Execute:

```powershell
flutter run --dart-define-from-file=env/prod.json
flutter build apk --release --dart-define-from-file=env/prod.json
```

**Importante:** o aplicativo possui um modo de desenvolvimento com valores públicos predefinidos e variáveis MQTT opcionais. Para um APK distribuível, **use `SENSORA_ENV=prod`**: as credenciais MQTT de usuário são buscadas durante a execução através da Edge Function `mqtt-session`. Não insira `MQTT_PASSWORD`, credenciais de serviço ou chaves privadas no APK.

O APK compilado sai normalmente em `sensora_app/build/app/outputs/flutter-apk/app-release.apk`. A compilação do APK de release não substitui um teste de instalação em Android real.

## Sensor demonstrador — ESP32 + DHT11

- Sensor digital **DHT11**, conectado ao **GPIO 4** da ESP32, alimentado por **3V3** e GND (pull-up quando necessário).
- Broker: **EMQX Cloud**, MQTT protegido por **TLS**, porta **8883**.
- Publicações **QoS 0** pelo `PubSubClient`:

| Tópico | Conteúdo | Frequência nominal |
|---|---|---|
| `horta-das-flores/sensor-temperatura/temperatura` | temperatura em °C, texto numérico | 10 s |
| `horta-das-flores/sensor-temperatura/umidade` | umidade relativa em %, texto numérico | 10 s |
| `horta-das-flores/sensor-temperatura/telemetria` | JSON com `temperature`, `humidity` e metadados | 60 s |

O firmware demonstrador **não assina tópicos nem recebe comandos MQTT**, não controla LED e mostra no Monitor Serial a ligação Wi-Fi, o IP, NTP (UTC), a conexão MQTT e a publicação dos valores.

Exemplo ilustrativo (substitua por mensagem real na apresentação):

```json
{
  "device_id": "ESP32-TempHumi",
  "temperature": 26.30,
  "temperature_unit": "C",
  "humidity": 70.00,
  "humidity_unit": "%",
  "timestamp": "2026-11-23T20:43:54Z"
}
```

Os campos numéricos **`temperature`** e **`humidity`** foram mantidos por compatibilidade com a ingestão existente. O histórico da Temp&Humi é obtido do tópico `/telemetria`, não das mensagens rápidas de 10 segundos.

## Qualidade, testes e limites

- Na última validação comunicada do aplicativo: `flutter analyze` sem problemas; **155 testes Flutter aprovados**.
- A gravação Temp&Humi foi observada no Supabase em **5 minutos distintos por sensor**, após atualização de ingestão.
- Firmware DHT11 revisado a partir do código original, **ainda precisa ser compilado na Arduino IDE, gravado e verificado no hardware**.
- A funcionalidade de reservatório foi validada por testes de software; o sensor ultrassônico físico ainda não foi testado no projeto.
- Leituras do DHT11 têm precisão limitada; não utilizar como instrumento calibrado.

## Segurança e publicação

- **Nunca versione** `secrets.h`, `env/dev.json`, `env/prod.json`, senhas, tokens, certificados privados ou chaves de assinatura.
- A chave **publicável** do Supabase não é `service_role`. A proteção dos dados requer RLS e autorização no backend.
- O certificado CA público da conexão TLS da ESP32 **não é uma senha**.
- A publicação de um repositório privado no GitHub exige compartilhar acesso com o avaliador; um link ou QR code sozinho não libera leitura.
- Revise toda a árvore versionada com `git status`, `.gitignore` e um scanner de segredos antes de tornar o repositório público.

## Apresentação e documentação

Disciplina: **Desenvolvimento de Sistemas de IoT** — Horta das Flores.

Entrega do sensor: demonstração **ESP32 + DHT11** com Wi-Fi, NTP, broker TLS, MQTT e teste físico; slides de **10 páginas / 6 minutos** e demonstração prática de **6 minutos**. Consulte o pacote de slides e o roteiro de apresentação fornecidos separadamente.

## Repositório

https://github.com/Freezo12/Senulora

---

*Senulora v8 — monitoramento IoT com foco em visualização, histórico e administração segura de dispositivos.*
