# Identidade visual do Sensora — v8

## Conceito aprovado

Marca visual baseada em **sensoriamento, conectividade IoT e analise de dados**, sem associar a marca exclusivamente a um tipo de sensor. O simbolo integra uma faixa em S, ondas de conectividade, pontos de grafico e barras ascendentes.

## Paleta visual

| Cor | Hex | Uso sugerido |
|---|---|---|
| Azul-noturno | `#0B1B4D` | Fundo do icone, splash, superficies de marca |
| Lavanda | `#8B6CFF` | Cor de destaque da identidade |
| Lilas claro | `#D8C8FF` | Elementos secundarios e contraste |
| Ciano | `#00C2FF` | Ondas de conectividade e detalhes de dados |
| Branco suave | `#F7F8FF` | Fundos claros e materiais |

Essas cores sao da nova identidade de marca. **Nao substituem automaticamente o tema de interface ja implementado**. Mudancas nas telas serao validadas separadamente para nao alterar o comportamento do app.

## Arquivos

- `assets/branding/app_icon.png`: icone padrao, fundo opaco.
- `assets/branding/adaptive_foreground.png`: primeiro plano em PNG transparente, para mascara adaptavel.
- `assets/branding/adaptive_monochrome.png`: silhueta tematica do Android 13+.
- `assets/branding/splash_logo.png`: simbolo central transparente para Android 12+.
- `flutter_launcher_icons.yaml`: configuracao para gerar icones Android.
- `flutter_native_splash.yaml`: configuracao da tela de abertura nativa.

## Regras

- Nao inserir nome ou textos pequenos no icone.
- Preservar margens internas para mascaras circulares do Android.
- Usar a marca apenas como indicativo visual; nenhum dado MQTT ou medicao e representado pela figura.
- Conferir aparencia no modo claro e escuro.
- A splash nativa do Android 12+ so permite fundo de cor solida e icone central; nao e uma tela Flutter customizada.

## Verificacao de qualidade antes da publicacao

1. Icone legivel nas dimensoes 48, 72, 96 e 192 px.
2. Icone adaptavel sem cortes em mascara circular, quadrada e formato arredondado.
3. Android 13+ modo iconico tematico (monocromatico).
4. Splash aparece ao abrir pelo launcher e nao fica presa apos carregar o Flutter.
5. Confirmar nome exibido Sensora e `applicationId=com.sensora.iot`.
6. Validar capturas para a ficha da Google Play apos testes.
