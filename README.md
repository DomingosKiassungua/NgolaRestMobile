# Ngolarest Flutter

App móvel para gestão de restaurante — Android e iOS.
Backend: Laravel (API já gerada no pacote `ngolarest-api`).

---

## Estrutura de ficheiros

```
lib/
├── main.dart                         ← Entrada da app + SplashScreen
├── core/
│   ├── api/api_client.dart           ← Dio + interceptor de token + erros
│   ├── storage/storage_service.dart  ← SecureStorage (token, impressora) + Hive (cache)
│   └── theme/app_theme.dart          ← Cores, tipografia, tema
├── models/models.dart                ← Familia, Artigo, Ala, Mesa, Pedido, PedidoItem, Usuario
├── services/
│   ├── services.dart                 ← AuthService, CardapioService, MesaService, PedidoService
│   └── bluetooth_printer_service.dart← Scan BLE, conectar, ESC/POS, imprimir
├── providers/providers.dart          ← Riverpod: providers + notifiers de estado
└── screens/
    ├── auth/login_screen.dart        ← Login email+password e PIN pad
    ├── mesas/mesas_screen.dart       ← Mapa de mesas por ala com estados visuais
    ├── pedido/pedido_screen.dart     ← Cardápio + conta + enviar cozinha + fechar
    └── impressora/impressora_screen.dart ← Scan BLE, formato 58/80mm, teste
```

---

## Setup inicial

### 1. Instalar dependências
```bash
flutter pub get
```

### 2. Configurar URL da API
Edita `lib/core/api/api_client.dart`:
```dart
static const _baseUrl = 'http://SEU_IP_SERVIDOR/api';
```
Em produção usa o domínio: `https://ngolarest.ao/api`

### 3. Permissões Android
Copia o conteúdo de `android_permissions.xml` para o teu
`android/app/src/main/AndroidManifest.xml` antes de `<application>`.

Verifica o `minSdkVersion = 21` em `android/app/build.gradle`.

### 4. Correr a app
```bash
# Dispositivo físico (recomendado para testar Bluetooth)
flutter run

# APK para distribuição interna
flutter build apk --release
```

---

## Fluxo da app

```
Splash → verifica token guardado
  ├── tem token → Mesas
  └── sem token → Login

Login (email ou PIN)
  └── sucesso → Mesas

Mesas (mapa por ala)
  ├── mesa livre   → confirmar → abrir pedido → Pedido
  └── mesa ocupada → carregar pedido → Pedido

Pedido
  ├── Tab Cardápio → seleccionar família → adicionar artigos
  ├── Tab Conta    → ver items, cancelar items, ver total
  ├── Enviar à cozinha (botão appbar)
  ├── Imprimir consulta → BLE → impressora → ESC/POS
  └── Fechar mesa → confirmar → fechar API → imprimir fecho → voltar Mesas

Configuração Impressora (/impressora)
  ├── Scan BLE → lista impressoras encontradas
  ├── Conectar → guardar MAC
  ├── Configurar: 58mm/80mm, corte, charset
  └── Teste de impressão
```

---

## Impressoras testadas
- Xprinter XP-58IIK / XP-80
- HPRT HM-E300
- Goojprt PT-210
- Rongta RPP300

Se a tua impressora não conectar automaticamente pelo UUID padrão,
usa o app **nRF Connect** (Android) para descobrir os UUIDs BLE reais
e edita `bluetooth_printer_service.dart`:
```dart
const _serviceUuid   = 'XXXXXXXX-0000-1000-8000-00805f9b34fb';
const _charWriteUuid = 'YYYYYYYY-0000-1000-8000-00805f9b34fb';
```

---

## Roles e permissões
| Role      | Acesso |
|-----------|--------|
| admin     | Tudo   |
| empregado | Mesas, pedidos, impressão |
| cozinha   | (expandir: ecrã de cozinha no futuro) |

---

## Próximos passos sugeridos
- [ ] Ecrã de cozinha (ver pedidos em tempo real)
- [ ] Push notifications quando pedido fica pronto
- [ ] Modo tablet (grid de mesas maior)
- [ ] Relatório do dia (total de vendas)
- [ ] Suporte a múltiplas impressoras (cozinha + bar)
