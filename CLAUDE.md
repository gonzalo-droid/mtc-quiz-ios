# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

iOS counterpart of **MTCQuiz**, an app for practising Peru's MTC (Ministerio de Transportes y
Comunicaciones) traffic-rules exam. Repo `gonzalo-droid/mtc-quiz-ios`; the Android original lives in
`gonzalo-droid/mtc-quiz` and is the source of truth for behaviour — see
[Perfil de paridad](#perfil-de-paridad).

SwiftUI, iOS 17+, no backend: the nine question banks ship as JSON inside the app. Firebase is there
only for Crashlytics and Analytics, in Release builds (see **Firebase** below).

## Build & Run

The Xcode project (`mtcquiz.xcodeproj`) holds a **deliberately thin app target** — only
`mtcquizApp.swift` and `Route.swift`. Everything else lives in local SPM packages under `Packages/`,
one per layer or feature, each with its own scheme.

```bash
# Discover the real scheme and destination names instead of guessing
xcodebuild -list -project mtcquiz.xcodeproj
xcrun simctl list devices available

# Build one package
xcodebuild build -scheme MTCDesignSystem \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/mtcds-verify

# Test one package — always through xcodebuild, never plain `swift test`
xcodebuild test -scheme MTCSettingsFeature \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

`swift test` does not work here: the packages build against the iOS simulator SDK, so a macOS
toolchain run fails on UIKit/SwiftUI symbols. Build every package your change touches — they
compile separately, and a break in one is invisible from another's scheme.

## Architecture

**Clean Architecture per package.** Dependencies point inward: features → `MTCDomain` (+
`MTCDesignSystem` for UI), and nothing depends on a feature.

```
mtcquiz/                       app target (thin)
├── mtcquizApp.swift           @main — composition root: builds every repository and the
│                              ads manager, hands them to RootView by constructor
└── Route.swift                enum Route: every destination in the app

Packages/
├── MTCDomain/                 pure Swift: models (Question, Category, Evaluation,
│                              SubscriptionPlan) and repository protocols. No UI, no I/O.
├── MTCData/                   LocalQuestionRepository, LocalCategoryRepository,
│                              UserDefaultsPreferencesRepository, SwiftData repositories,
│                              LocalQuestionImageResolver + Resources/ (JSON + images)
├── MTCDesignSystem/           MTCColor, MTCTypography, Color+Hex, AnswerOptionRow,
│                              QuestionAnswerCard, QuestionImageStrip, VehicleIllustration,
│                              LegalWebView
└── MTC<Feature>Feature/       Home, Detail, Evaluation, QuestionReview, PDF, Settings,
                               Premium, Onboarding, Ads — view + view model per screen
```

### Key patterns

**Dependency injection is manual and explicit.** `mtcquizApp` constructs the repositories once and
passes them down as `let` properties; view models take them as `init` parameters. There is no DI
container, no `@EnvironmentObject` graph and no DI framework — don't introduce one.

**Observation is `@Observable`**, not `ObservableObject`: view models are
`@MainActor @Observable public final class …ViewModel` exposing `private(set) var state`. Don't mix
the two systems in one view.

**Navigation** is a `TabView` in `RootView` with three tabs — Inicio, Progreso, Ajustes — like
Android's `NavigationBar`. Inicio and Ajustes each own a `NavigationStack` (`path`,
`settingsPath`); Progreso pushes nothing. Every destination is a `case` of `Route` resolved by one
`destination(for:path:)`, which also hides the tab bar on every pushed screen, as Android does. Popping is by count (`path.removeLast(2)` to skip the evaluation and its
summary) and the comments in `mtcquizApp.swift` state the stack shape at each call site — keep them
true if the stack changes.

**Persistence**
- SwiftData `ModelContainer` for `EvaluationRecord` and `DismissedQuestionRecord`, built in
  `mtcquizApp.init()`.
- `UserDefaultsPreferencesRepository` for evaluation settings.
- `ReviewPrompter` (`MTCEvaluationFeature`) in `UserDefaults` under `review_prompt_*`: when to ask
  for an App Store rating. Not settings, so not in the parity table of preference keys.
- `@AppStorage` directly in `RootView` for `theme_mode` and `onboarding_shown`.

**Firebase**: Crashlytics + Analytics only (SPM `firebase-ios-sdk` on the app target, not in a
package), started by `mtcquizApp.configureFirebase()` **in Release only** — Debug and simulator
runs never report. Same Firebase project as Android (`mtcquiz-d8c5f`), iOS app "MTCQuiz iOS".
`mtcquiz/GoogleService-Info.plist` is **local and gitignored**, like Android's
`google-services.json`: a fresh clone builds and runs without it (Firebase just stays off), but a
store archive needs it — download it from Firebase console → Configuración del proyecto → MTCQuiz
iOS. The "Upload dSYMs to Crashlytics" build phase runs only for Release on `iphoneos` and skips
itself without the plist; it needs `ENABLE_USER_SCRIPT_SANDBOXING = NO` on the target, and
Analytics needs `OTHER_LDFLAGS = -ObjC`. No Remote Config, Auth or other Firebase product: adding
one is still its own decision.

**Theme**: the app follows the system by default and can be forced light or dark from Settings
(`theme_mode` ∈ `system` / `light` / `dark`). `nil` means "follow the system", matching Android's
`isSystemInDarkTheme()`. Colours come from `MTCColor`, fonts from `MTCTypography`.

**Question banks**: `Packages/MTCData/Sources/MTCData/Resources/Questions/<examId>_questions.json`
plus `Resources/Images/`. They are **copied verbatim from Android's `app/src/main/assets/`** — see
the parity profile before touching them. `MTCDataTests` pins the structural invariants, including
the documented exceptions (the id ranges that restart in a3b/a3c, the gap at a2b 267). The three
B-II banks are the 2020 balotario (Resolución Directoral 004-2020-MTC/18): B-IIa and B-IIb share the
same 200 questions, and most of their signs are A-I's images.

**Premium is a UI-only stub.** `PremiumViewModel.subscribe()` is an intentional no-op,
`availablePlans` is always empty, and `isPremiumUser()` in `mtcquizApp.swift` returns a hardcoded
`false`. Everything premium-aware reads that one hook: ads, the Home crown, the Settings row and
`PremiumViewModel(isPremium:)` (the paywall's "¡Eres Premium!"). There is no StoreKit code in the app.
**And it is hidden:** `offersPremium = false` in `mtcquizApp.swift` passes `nil` for the Home crown
and the Settings row and suppresses the "¿Cansado de los anuncios?" dialog, because App Review
rejects purchase buttons that do nothing. Flip it to `true` in the same change that ships billing.
Android does show Premium (it has real billing): this is a deliberate divergence, not a gap.

**Ads**: `GoogleAdsManager` (package `MTCAdsFeature`) wraps Google Mobile Ads. Four placements:
- a bottom banner on Home and Detail (`BannerAdView`);
- a banner after every `studyBannerInterval` (10) questions in Estudiar — `InlineBannerAdsHost` +
  `InlineBannerAdSlot` injected into `QuestionReviewView`, one cached `BannerView` per slot, none
  while searching, none after the last question;
- the evaluation interstitial, every 3rd start, through `AdsManaging.gateEvaluationStart`; after one
  that actually ran, Detail offers "¿Cansado de los anuncios?";
- a rewarded ad on the PDF screen's "Descargar" button (never on opening the PDF from Detail):
  `PDFViewModel` asks first ("Descarga gratis con un anuncio"), downloads straight away when no ad
  is loaded, and holds the download back only when the user closes the ad early. It is presented
  through `RootViewController.whenSettled`, because it starts from an alert that is still going away.
Ad unit IDs are hardcoded in `mtcquizApp.swift`: Google's sample units under `#if DEBUG`, the real
ones in Release.

### Strings

**Every user-facing string is hardcoded Spanish.** This project has no `Localizable.strings` and no
String Catalog, by decision. Don't introduce localization as a side effect of another change; if
the app ever needs a second language, that is its own task.

## Deployment

- **Minimum iOS 17**, app and packages alike. The app target inherited an accidental 26.2 from
  Xcode's scaffold (project-level setting, never overridden) until PR #10 brought it to 17.0.
  Nothing in the code needs more than 17: there is no iOS availability guard anywhere, and Swift
  rejects a too-new API at compile time. Runtime-verified on iOS 18.0; no iOS 17 simulator runtime
  was available to check 17.x itself.
- Bundle ID `com.gonzadev.mtcquiz`, `MARKETING_VERSION` 1.2.0.
- **Nombre bajo el ícono: "Simulacro MTC"** (`CFBundleDisplayName` en `Info.plist`; "MTCQuiz" hasta
  la 1.1.0), igual que en Android. Sin esa clave iOS usaba el nombre del target, "mtcquiz" en
  minúsculas, también en el aviso de rastreo. Es independiente del nombre en App Store ("Simulacro
  MTC Brevete 2027"), que lleva el año y cambia cada enero.
- **Capturas de App Store**: App Store Connect pide las de iPhone de 6,1"/6,3" (1206 × 2622) y las
  reduce para los demás tamaños; ya no pide 6,9". Las de la 1.0 están en
  `docs/release/screenshots-6.3/`, sacadas de un build Release con `isPremiumUser()` en `true` solo
  localmente; las de la 1.0.1, con titulares, en `docs/tienda/salida/ios/1206x2622/` (generadas desde
  `docs/tienda/guion.json`; hoy se sacan las capturas con `-hideAds` en Debug).
- **Las capturas de tienda no se suben a git** (2026-11-21, en `.gitignore`): `screenshots-6.3/`,
  `docs/tienda/capturas/` y `docs/tienda/salida/` existen solo en el disco local, en WebP calidad 95.
  Sí se versionan `docs/tienda/guion.json`, que regenera las láminas en PNG, y `docs/screen/`
  (WebP), porque el README lo muestra. En otro clon hay que sacar las capturas de nuevo. Ninguna
  imagen de `docs/` entra en un build. App Store Connect **no acepta WebP**: para volver a subir
  una, conviértela antes (`sips -s format png in.webp --out out.png`) o regenera con el guion.
- **Solo iPhone** (`TARGETED_DEVICE_FAMILY = 1`, desde el build 5, 2026-11-16): decisión de
  publicación para no exigir capturas ni revisión en iPad. En iPad se instala en modo
  compatibilidad. Volver a `"1,2"` es una decisión de producto, no un arreglo.
- No linting configured.

## Working process

Design specs and implementation plans live in `docs/superpowers/specs/` and
`docs/superpowers/plans/`, one per piece of work, committed alongside the code. Screenshots of each
screen are in `docs/screen/`.

Work happens on a branch and lands through a PR to `master` — see the parity profile for the naming
convention.

---

## Perfil de paridad

Capa específica de este proyecto para el agente `android-to-ios-sync`. El agente es genérico y no
sabe nada de MTCQuiz: todo lo concreto lo lee de aquí. Si algo de esta sección deja de ser cierto,
corrígelo aquí — el agente la trata como autoridad por encima de sus propios hábitos.

**1. El par**

| | Ruta | Remoto |
|---|---|---|
| Android (sólo lectura) | `/Volumes/Neko/AndroidStudioProjects/MTCQuiz` | `gonzalo-droid/mtc-quiz` |
| iOS (donde se escribe) | `/Volumes/Neko/apps_ios/mtcquiz` | `gonzalo-droid/mtc-quiz-ios` |

No hay tag de sincronización en el repo Android.

**Estado de paridad (hasta que exista `PARITY.md`, esta línea es el libro mayor):** iOS `master`
equivale a Android `2c28935` — ver "Referencia de paridad" más abajo, la vigente, con sus
divergencias y la brecha de UMP. Lo que queda de esta línea es histórico: lo portado desde el punto
de partida `docs/superpowers/specs/2026-09-07-android-homologation-design.md` (Android #16–#20), más el
shuffle del simulacro (Android `e892b0f` → iOS #9), la figura de la pregunta 93 en los bancos A
(Android #21 → iOS #12, re-mergeado como #13 tras un force push) y el título "Ajustes de
evaluación" (Android `e14192f` → iOS `fix/customize-screen-title`). Si mueves Android o portas
algo, actualiza esta línea. Cerradas además las brechas que la auditoría encontró y no venían de un
commit puntual de Android: barra de progreso de la evaluación, "Trámites asociados", fila Premium
según estado y corona de Home (PRs #16–#18).

**Auditoría 2026-10 (contra Android `344cc14`):** cerrada en iOS en los PRs #22–#24 —
`fix/evaluation-copy-and-header` (alertas de cancelar y de tiempo, "Terminar evaluación",
cabecera "n/total" + título de categoría + "N.- ", etiquetas "Total …" del resumen, "Buscar..."),
`fix/pdf-download-interstitial` (el intersticial de PDF cuenta en "Descargar", no al abrir) y
`fix/settings-detail-paywall` (botón de Configuraciones en Detail, orden de Configuraciones,
paywall leyendo `isPremiumUser()`). El lado Android de la misma auditoría (textos que Android
cambia para igualar a iOS, "Términos y condiciones", registro de la respuesta al verificar) está en
**Android PR #27**, mergeado el 2026-10-03.

**Revisión pre-lanzamiento 2026-11-13:** Android #28 (1.2.5, versionCode 10) ↔ iOS #26, mergeados el
mismo día. En los dos: errores frecuentes y descartes identificados por `frequentErrorKey` (banco +
id + texto, mismo FNV-1a) y bancos B sin la clase de la señal en las opciones 13–15. Sólo Android: la
clave de la lista de Estudio (iOS ya usaba `\.offset`). Sólo iOS: ícono, `PrivacyInfo.xcprivacy`,
premium oculto (`offersPremium`), anuncios de prueba en Debug, `SKAdNetworkItems`, export compliance
y `ModelContainer` sin `try!` en disco.

**Flag de oferta premium 2026-11-14 (Android #33, `ec97767`):** Android apaga la oferta premium (no
el entitlement) con Firebase Remote Config — parámetro `premium_enabled`, default `true`,
`FeatureFlagsRepository.isPremiumOfferEnabled`, se activa en el arranque — y lo lee en las mismas
cinco pantallas que iOS ya tapa con `offersPremium`: corona de Home, fila de Configuraciones,
`PremiumUpsellDialog` tras el anuncio de Detail y de PDF (el de PDF ya no existe desde el banner de
Estudiar, ver abajo), y `PremiumViewModel.isPaywallAvailable`
del paywall. Paridad de comportamiento visible, por una constante en vez de un flag remoto — **a
propósito, no se porta Remote Config sin preguntar** (perfil §6: de Firebase solo Crashlytics y Analytics). Dos divergencias
latentes, sin efecto mientras `isPremiumUser()` sea `false` fijo, documentadas para cuando llegue el
billing real:
- Android sigue mostrando "Premium ✓" a quien ya compró, aun con la oferta apagada; en iOS
  `onPremium == nil` en `SettingsView.swift` oculta la fila entera. Ajuste de una línea cuando haya
  entitlement real: `mtcquizApp.swift:238` necesitaría `offersPremium || isPremiumUser()`.
- El paywall de Android se cierra solo (`navigateBack()`) si la oferta se apaga con él abierto; en
  iOS no hace falta mientras `offersPremium` sea una constante de compilación.

**Banner en Estudiar y PDF con recompensa 2026-11-16:** iOS `feat/study-banner-pdf-rewarded` porta
la rama Android del mismo nombre, que Android mergeó ese mismo día (#35, `5c2d83b`). Banner cada 10
preguntas en Estudiar y anuncio con recompensa en "Descargar" del PDF, que reemplaza al intersticial
de PDF y al "¿Cansado de los anuncios?" que lo seguía (la opción Premium vive ahora en la alerta,
`onGoToPremium`, `nil` mientras `offersPremium == false`). Sólo iOS: el cuerpo de la alerta habla de
"Archivos" (iOS no guarda en Descargas) y el intervalo es una constante en vez de Remote Config
(Android acepta 0 para apagarlo y sube a 5 los valores menores; iOS fija 10, su default). Spec:
`docs/superpowers/specs/2026-11-16-study-banner-pdf-rewarded-design.md`. Revisado el 2026-12-07
contra la versión mergeada de Android: mismas reglas y mismos textos.

**Consentimiento UMP 2026-11-16 (Android #34, `2d363f0`) — brecha abierta en iOS.** Los dos muestran
el formulario de Google antes de los anuncios, pero Android además arranca AdMob solo si UMP permite
pedir anuncios (`canRequestAds`) y muestra "Privacidad de anuncios" en Configuraciones donde UMP lo
exige. iOS arranca AdMob siempre (`TrackingConsentCoordinator.requestConsentAndStartAds`) y no tiene
esa fila. Sin efecto práctico mientras la app solo se distribuya en Perú; hay que cerrarla antes de
abrirla a la EEE, el Reino Unido o Suiza.

**Textos corregidos solo en iOS 2026-11-17 (`fix/display-name-and-copy`, build 6):** "Prepárate para
tu evaluación" con tilde en Home y "1 evaluación" en singular en Estadísticas. Android los
igualó: el singular en `a26dc4d` y la tilde en la rama `chore/release-1.2.7` (Android PR #39, 1.2.7).

**Referencia de paridad: Android `2c28935`** (merge de #40, 1.2.7 más Crashlytics/Analytics solo en
release). iOS master la iguala más las divergencias anotadas arriba y la brecha de UMP. De
`70cf187..2c28935`: #34 UMP (brecha, arriba), #35 banner y recompensa (iOS #34), `ea1c5ac` anuncios
ocultos en debug (iOS `-hideAds`, #40), `a26dc4d` y #39 textos (ya estaban en iOS), #38 URLs legales
(iOS #44), #40 Firebase solo en release (iOS #46 nació así); el resto son docs y versiones.

**Ojo al calcular brechas:** esa homologación se armó por números de PR y se le escaparon dos
commits directos, sin PR: `e892b0f` y `e14192f`. Revisa siempre los commits directos además de los
merges:

```bash
git -C /Volumes/Neko/AndroidStudioProjects/MTCQuiz log --first-parent --no-merges <sha-de-la-última-paridad>..origin/master
```

Revisados hasta `2c28935`: los demás commits directos son docs, ids de AdMob y claves de build.

**2. Build y tests** — ver [Build & Run](#build--run). Nada se compila "a nivel de app": se compila
y se testea **por paquete**, con el scheme del paquete. `swift test` no sirve (SDK del simulador).
Tests con **Swift Testing** (`@Test`, `#expect`, `@Test(arguments:)`), fakes a mano sobre los
protocolos de `MTCDomain`, sin framework de mocking. Compila todos los paquetes que toques: se
compilan por separado.

Los schemes son el de la app (`mtcquiz`) y uno por paquete: `MTCDomain`, `MTCData`,
`MTCDesignSystem`, `MTCAdsFeature`, `MTCDetailFeature`, `MTCEvaluationFeature`, `MTCHomeFeature`,
`MTCOnboardingFeature`, `MTCPDFFeature`, `MTCPremiumFeature`, `MTCQuestionReviewFeature`,
`MTCSettingsFeature`. Todos tienen tests salvo `MTCOnboardingFeature`. Para correrlos todos (desde
la raíz del repo):

```bash
for d in Packages/*/; do
  s=$(basename "$d"); [ -d "$d/Tests" ] || continue
  (cd "$d" && xcodebuild test -scheme "$s" -destination 'platform=iOS Simulator,name=iPhone 17' -quiet >/dev/null 2>&1) \
    && echo "ok      $s" || echo "FALLÓ   $s"
done
```

Los fakes de repositorio en los tests de features (`FakeQuestionRepository`, etc.) son
deterministas a propósito — no los "alinees" con el comportamiento aleatorio del repositorio real.

**3. Arquitectura** — ver [Architecture](#architecture). Los tres puntos donde este proyecto se
aparta de lo que un port suele asumir:

- **DI manual por constructor** desde `mtcquizApp`, sin contenedor ni `@EnvironmentObject`.
- **`@Observable`**, no `ObservableObject` — mezclarlos rompe la observación.
- **Un solo `NavigationStack`** con `Route` y navegación por conteo (`path.removeLast(n)`).

**4. Design system** — `MTCColor` y `MTCTypography` en `MTCDesignSystem`; nunca un hex ni un nombre
de fuente en una vista (`Color+Hex` existe para definir los tokens, no para usarlo en pantallas).
La app **no es dark-only**: respeta `theme_mode` (`system`/`light`/`dark`), así que cualquier
pantalla nueva tiene que verse bien en los dos esquemas.

**El dorado del premium son tokens:** `MTCColor.premiumGold` / `premiumAmber` (el degradado de
Android) y `MTCColor.onPremiumGold` para texto e íconos encima. **Nunca blanco sobre el dorado**:
da 1,79:1, por debajo incluso del 3:1 de WCAG para texto grande. Android usa ya el mismo
`onPremiumGold`.

**Una excepción que ya existe, y que no es precedente:**
- `PremiumView` fuerza `.preferredColorScheme(.dark)` a propósito: el paywall tiene fondo degradado
  fijo. El comentario del archivo documenta un efecto conocido: con tema "Claro", la barra de estado
  puede quedar ilegible.

Reutiliza antes de escribir: `AnswerOptionRow`, `QuestionAnswerCard`, `QuestionImageStrip`,
`VehicleIllustration`, `LegalWebView`. Lo compartido entre features va a `MTCDesignSystem`, nunca
duplicado en dos paquetes.

**5. Localización** — **no hay.** Todo el texto visible es español hardcodeado. Al portar una
pantalla de Android, toma la redacción de su `strings.xml` y escríbela directo en la vista.
**No introduzcas String Catalog ni `Localizable.strings`** como efecto secundario de un port.

El proyecto declara **español como idioma de desarrollo** (`developmentRegion = es` en el
`.pbxproj`, `CFBundleDevelopmentRegion = es` en el binario). De ahí salen en español los textos que
pone el sistema y no la app: "Atrás", "Cancelar", los menús de edición. Con `en` —como estaba hasta
el 2026-09-19— esos textos aparecían en inglés en una app por lo demás toda en español.

El corolario: **toda fecha o número formateado se fija a `Locale(identifier: "es")`** (español
genérico, no `es-PE`, para evitar variantes regionales de CLDR), como hace `SummaryView`. Un
`.formatted()` sin locale sigue el idioma del dispositivo y mete inglés en una pantalla en español —
ese fue exactamente el bug que arregló el PR #7.

**6. Decisiones de producto que condicionan el port**

- **Premium es un stub de UI y no hay StoreKit.** `subscribe()` es un no-op deliberado,
  `availablePlans` siempre vacío, `isPremiumUser()` devuelve `false` fijo; es la única fuente del
  estado premium (anuncios, corona, fila de Configuraciones y paywall). **Y está oculto** (`offersPremium = false`):
  sin corona, sin fila de Configuraciones y sin el diálogo de upsell, porque App Review rechaza botones
  de compra que no hacen nada. Es una divergencia deliberada con Android, no una brecha de paridad. Portar trabajo de billing de Android significa portar el comportamiento *alrededor*
  del entitlement — gates, paywall, qué muestra la app — y **nunca** cablear StoreKit 2. El billing
  real es su propia tarea y su propio fork: si un port parece exigirlo, párate y pregunta.
  **Hay una implementación de StoreKit 2 a medio hacer** en la rama `feat/ios-storekit2-billing`
  (`f47af7a`): `PremiumRepository`, `StoreKitPremiumRepository` con tests, el paywall conectado a
  ese repositorio y un `Configuration.storekit`. Quedó sin commitear desde el 2026-08-17 y se
  guardó tal cual el 2026-09-18: no está compilada, ni probada, ni revisada, y está basada en un
  `master` anterior a los PRs #5–#14. Si se retoma el billing, empieza por ahí — actualízala sobre
  `master` antes de nada — en vez de escribirlo de cero.
- **Sin backend; de Firebase solo Crashlytics y Analytics** (desde la 1.0.2, en Release). Android
  usa además Auth, Realtime Database, Remote Config y Performance: en iOS no existen y no se portan
  sin preguntar.
- **Anuncios**: AdMob con ids de unidad hardcodeados. El intersticial de inicio de evaluación es
  por contador y se muestra cuando `count > 0 && count % 3 == 0`; el contador se incrementa
  **antes** de decidir: `record…()` → `should…()` → `show…()`, dentro de
  `AdsManaging.gateEvaluationStart`. La descarga del PDF (el botón "Descargar", **no** abrirla) va
  por un anuncio con recompensa en cada descarga, sin contador: si no hay anuncio listo se descarga
  igual, y sólo `.skipped` (cerrarlo antes) frena la descarga. En Estudiar, un banner cada 10
  preguntas (Android lo lee de Remote Config `study_banner_interval`; iOS, constante). Son las
  mismas reglas que Android; respétalas en vez de inventar otras.

**Código de Android que parece brecha y no lo es.** Está compilado pero es inalcanzable. No lo portes,
y no lo cuentes en una auditoría:

- **Login / Firebase Auth** (todo el módulo `auth`): el gate `if (isLoggedIn) HomeScreenRoute else
  LoginScreenRoute` está comentado en `NavigationRoot.kt:63`. A `LoginScreenRoute` solo se llega por
  el logout, que no tiene botón en `ConfigurationScreen`.
- **Lottie**: declarado en 8 `build.gradle.kts`, con cero usos de `LottieAnimation` /
  `rememberLottieComposition`.

Si alguno de estos se vuelve alcanzable en Android, deja de estar en esta lista y pasa a ser una
brecha de verdad.

**7. Valores que nunca cruzan de plataforma… y los que sí**

Este proyecto es la excepción que confirma la regla: **los bancos de preguntas se copian verbatim
desde Android.** Los nueve `<examId>_questions.json` de
`Packages/MTCData/Sources/MTCData/Resources/Questions/` se reemplazan tal cual con
`app/src/main/assets/json/*.json` de Android — mismo JSON, sin transformación.

La regla que gobierna esos datos, idéntica a la de Android: **el PDF del balotario es la fuente de
verdad**, cada banco se compara sólo con el suyo, y las erratas de imprenta se copian tal cual. Una
respuesta "más correcta" que la del PDF hace fallar el examen real. Nunca homologues contenido entre
bancos aunque una misma pregunta aparezca en varios con respuestas distintas. Los scripts de
auditoría viven en el repo **Android**
(`.claude/skills/mtc-question-extractor/scripts/audit_questions.py` y `audit_images.py`) y se pueden
apuntar a la copia de iOS.

**Si Android vuelve a extraer imágenes, no copies a ciegas.** `extract_images.py` asigna cada
figura a la fila donde cae su borde superior, y así terminó la figura de la 93 pegada a la 92 (a
2 px del límite). `audit_images.py` ya detecta ese caso desde Android #21: córrelo sobre lo que vas
a copiar antes de copiarlo.

**No renumerar ids** aunque queden desordenados: `DismissedQuestionRecord.questionId` persiste una
clave que incluye el id (`frequentErrorKey`: banco + id + texto, el mismo hash FNV-1a que Android),
y renumerar —o corregir el texto— invalidaría esos descartes guardados.

Lo que sí es específico de plataforma y nunca se sincroniza: bundle id (`com.gonzadev.mtcquiz`),
ids de unidad de AdMob, product ids, firma, y **las claves de preferencias, que no coinciden a
propósito** y nadie debería "alinear" (renombrar una resetea el ajuste de todos los usuarios
actuales):

| Ajuste | iOS (`UserDefaults`, `Int`) | Android (DataStore) |
|---|---|---|
| Número de preguntas | `number_of_questions` | `number_questions` (`String`) |
| Duración | `evaluation_time_minutes` | `time_to_finish_evaluation` |
| % de aprobación | `pass_percentage` | `percentage_to_approved_evaluation` |
| Tema | `theme_mode` | `theme_mode` |
| Racha | `current_streak` | `current_streak` |

**8. Documentos que hay que mantener ciertos**

- `CHANGELOG.md` — **no existe todavía.** Si se crea, que siga Keep a Changelog en español, como el
  del repo Android. Mientras no exista, el registro de lo entregado es el PR y el spec.
- `PARITY.md` — el libro mayor de paridad. **Tampoco existe**: construirlo es entregable del primer
  run que lo necesite, reconstruido desde `docs/superpowers/specs/`, los comentarios `///` y el
  historial de PRs.
- `docs/superpowers/specs/` y `plans/` — este proyecto documenta cada trabajo antes de hacerlo.
  `2026-09-07-android-homologation-design.md` es el modelo a seguir para la próxima homologación.
- `CLAUDE.md` (este archivo) — si el trabajo vuelve falsa una afirmación, se corrige en el mismo pase.

**9. Rama, commits y PR**

- Rama en el repo iOS con prefijo por tipo de trabajo, no por herramienta: `feat/`, `fix/`, `data/`,
  `test/`, `docs/` + slug (`feat/evaluation-settings-redesign`, `data/align-question-banks`).
- **Aquí sí se pushea y se abre PR** contra `master`, uno por pieza de trabajo — así se hicieron los
  PRs #5–#8. Si una pieza depende de otra, se apila la rama sobre la anterior y se dice en el PR.
- Commits Conventional Commits **con asunto en inglés** y sin scope — todo el repo es iOS. Tipos en uso:
  `feat`, `fix`, `refactor`, `test`, `docs`, `style` y `data` (este último para cambios a los bancos de
  preguntas). Mira `git log --no-merges -20` antes de escribir uno.

**10. Trampas del repo**

- El checkout vive en un volumen externo (`/Volumes/Neko`). `core.fileMode` está en `true` hoy y no
  ha dado problemas; si aparece una avalancha de archivos "modificados" por bits de permisos,
  ponlo en `false` antes de commitear.
- **Nunca `git add -A`.** Hay `.build/` de SPM dentro de los paquetes y un `build/` en la raíz.
  Stagea por nombre.
- **Nunca `push --force` a `master`.** El 2026-09-18 un force push desde un clon desactualizado
  borró el merge del #12 sin que nadie lo notara: el PR seguía diciendo "Merged". Si un PR mergeado
  parece no estar en `master`, revisa `gh api repos/gonzalo-droid/mtc-quiz-ios/activity`.
- **Los simuladores se comparten con otras sesiones** (quoteAnime corre en los mismos). Antes de
  lanzar la app en uno ya arrancado, mira la barra de estado: un "◀ QuoteAnime" arriba a la izquierda
  significa que otra sesión lo está usando. Usa uno que hayas arrancado tú.
- **Para leer un ajuste que la app guardó, lee el plist de su contenedor**, no
  `simctl spawn … defaults read`: este último devolvió un valor viejo del dominio global mientras
  la app ya había escrito otro (2026-10-03, contador `ads_pdf_download_count`):
  `plutil -p "$(xcrun simctl get_app_container <udid> com.gonzadev.mtcquiz data)/Library/Preferences/com.gonzadev.mtcquiz.plist"`.
  `defaults write` sí sirve para sembrar ajustes antes de lanzar (`onboarding_shown`,
  `number_of_questions`, `evaluation_time_minutes`).
- Con dos simuladores llamados igual (hay dos "iPhone 17"), `-destination name=…` es ambiguo:
  usa `id=<udid>`. El 2026-10-03 el simulador de pruebas apareció apagado después de correr los
  tests de paquetes contra el mismo udid; si una captura falla con "device is not booted",
  `xcrun simctl boot` y reinstala.
- El target de la app es casi vacío a propósito: si vas a agregar una pantalla, va en un paquete,
  no en `mtcquiz/`. Lo único que crece ahí es `Route.swift` y el `switch` de `RootView`.
- Archivos fuente nuevos dentro de un paquete no necesitan paso en Xcode. Un **paquete nuevo**, un
  target o una dependencia sí tocan `project.pbxproj` o un `Package.swift`, y eso es un fork:
  pregunta primero.
