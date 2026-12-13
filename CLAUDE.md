# CLAUDE.md – instrukcja dla agenta piszącego kod

## Kontekst

- MyShoppingList to aplikacja do list zakupów z sublistami, synchronizacją przez iCloud i współdzieleniem list.
- Źródłem wymagań jest [PLAN.md](PLAN.md): ustalenia, opis ekranów, model danych, etapy i specyfikacje kroków. W razie wątpliwości PLAN.md ma pierwszeństwo przed domysłami.

## Platforma

- iOS 27.0, tylko iPhone. Inne platformy (Apple Watch, iPad, Mac, widżety) dojdą w kolejnych wersjach.
- SwiftUI.
- Zgodność z Apple Human Interface Guidelines: komponenty systemowe, standardowa nawigacja i gesty, systemowe kolory i fonty (Dynamic Type), ikony z SF Symbols.

## Zasady pracy

- Pracuj nad jednym małym krokiem naraz, zgodnie z jego specyfikacją w PLAN.md.
- Nie wychodź poza zakres kroku. Jeśli coś poza zakresem wydaje się potrzebne, opisz to w podsumowaniu zamiast to robić.
- **Nie wykonuj żadnych operacji git** (commit, gałęzie, push, stash itp.). Commity i gałęzie robi użytkownik.
- Nie twórz plików, które nie wynikają ze specyfikacji kroku.

## Architektura

- MVVM z `@Observable`. ViewModele oznaczone `@MainActor`.
- Ekrany w folderze `Screens/`, każdy ekran (widok i ViewModel) w osobnym podfolderze według funkcji: `Root/`, `Start/`, `Lists/`, `ListDetail/`. Elementy wspólne w `Core/`, komponenty widoków wielokrotnego użytku w `Core/UIComponents/`.
- Serwisy (dane, konto iCloud, synchronizacja) za protokołami, wstrzykiwane przez `init`.
- Wszystkie serwisy tworzone w jednym miejscu przy starcie aplikacji. Dzięki temu można podmieniać implementacje: pamięć → Core Data → iCloud.

## Styl kodu

- Formatowanie: swift-format (Apple), wcięcie tabulatorem (bez spacji), linia do 120 znaków.
- Nazewnictwo zgodne ze Swift API Design Guidelines.
- Jeden główny typ na plik; nazwa pliku = nazwa typu.
  - Wyjątek: protokół serwisu i jego implementacja są w jednym pliku nazwanym jak protokół, podzielonym na sekcje
    `// MARK: - Protokół` i `// MARK: - Implementacja` (wzór: `StartupService.swift`). Implementacja ma nazwę
    protokołu z przyrostkiem `Imp` (np. `StartupService` → `StartupServiceImp`).
- `private` domyślnie, szerszy dostęp tylko gdy potrzebny.
- `let` zamiast `var`, gdy wartość się nie zmienia.
- `guard` do wczesnego wyjścia. Po bloku `guard … else { … }` zawsze pusty wiersz.
  - Gdy `else` zawiera tylko `return` (lub `return` z prostą wartością), cały `guard` w jednym wierszu,
    np. `guard !name.isEmpty else { return }`. Gdy `else` ma więcej instrukcji, zapis wielowierszowy.
- Cytat wewnątrz stringa w apostrofach `'tekst'`, bez escapowanych cudzysłowów `\"tekst\"`,
  np. `"UI: tapped 'Dodaj listę'"`.
- `// MARK: -` do dzielenia dłuższych plików.
- Bez wymuszonego rozpakowania `!` (dozwolone tylko w testach).
- Puste wiersze w definicji typu (wzór: `RootViewModel.swift`):
  - między komentarzem opisującym rolę pliku a atrybutami/deklaracją typu,
  - po wierszu z deklaracją typu (`final class RootViewModel {`),
  - przed zamykającą klamrą typu.

  ```swift
  /// Decyduje, który ekran pokazać po uruchomieniu aplikacji.

  @MainActor
  @Observable
  final class RootViewModel {

  	private(set) var route: Route = .splash

  }
  ```

## Język

- Nazwy w kodzie (typy, funkcje, zmienne) po angielsku.
- Komentarze po polsku.
- Termin „sublista” (nie „pod-lista”), zgodnie z modelem danych (`sublists`).
- Wszystkie teksty widoczne w UI przez String Catalog (`Localizable.xcstrings`), po polsku i angielsku. Bez tekstów wpisanych na sztywno z pominięciem katalogu. Językiem głównym jest język angielski.
- Teksty UI dodawane ręcznie w `Localizable.xcstrings` (`"extractionState" : "manual"`) z opisowym kluczem
  `ekran.element`, np. `iCloudAlert.title`. W kodzie tylko stałe generowane przez Xcode
  (`STRING_CATALOG_GENERATE_SYMBOLS`), np. `Text(.iCloudAlertTitle)`, `Button(.iCloudAlertSignIn) { … }`.
  Bez literałów ani kluczy w postaci stringów w widokach.

## Widoki i komponenty

- Widok ma mieć około 100–150 linii. Dłuższy podziel.
- Wydziel komponent, gdy:
  - jest użyty w 2 lub więcej miejscach, albo
  - fragment ma więcej niż kilkanaście linii i utrudnia czytanie (nawet przy jednym użyciu).
- Komponenty dostają dane przez parametry, bez własnego ViewModelu.
- Elementy składowe ekranu używane tylko w nim (wiersz listy, przycisk, zawartość alertu itp.) wydzielaj
  w tym samym pliku do prywatnych właściwości lub metod, każdy w osobnej sekcji `// MARK: -`
  (wzór: `ListsView.swift`).
  - `body` zawiera tylko układ ekranu i odwołania do tych elementów.
  - Właściwość (`private var addListButton: some View`), gdy element nie potrzebuje parametrów;
    metoda (`private func listRow(_ list: ShoppingList) -> some View`), gdy potrzebuje.
  - `@ViewBuilder`, gdy element zwraca kilka widoków lub zawiera warunki.
  - Nazwa opisuje zawartość, np. `newListAlertContent` dla pola i przycisków alertu.
- Każdy widok ma `#Preview` z przykładowymi danymi.
- `HStack`, `VStack` (także `LazyHStack`, `LazyVStack`) zawsze z jawnym parametrem `spacing`. Gdy ma być odstęp
  domyślny, wpisz `spacing: nil` (domyślna wartość – odstęp dobierany automatycznie przez system).
- `ScrollView` zawsze z jawnym parametrem `showsIndicators` w inicjalizatorze, np.
  `ScrollView(.horizontal, showsIndicators: false)`, zamiast modyfikatora `.scrollIndicators(_:)`.
- `.padding` zawsze z jawną wartością odstępu, np. `.padding(.trailing, 16)` lub `.padding(16)`, zamiast
  `.padding(.trailing)` czy `.padding()` z ukrytą wartością domyślną.

## Asynchroniczność i błędy

- `async`/`await`, Swift 6 ze ścisłym sprawdzaniem współbieżności (strict concurrency).
- Metody serwisów są `async throws` i rzucają własne typy błędów (`enum` zgodny z `Error`).
- ViewModel przechwytuje błąd i ustawia stan błędu.
- Widok pokazuje zrozumiały alert, bez szczegółów technicznych.
- Szczegóły techniczne błędu trafiają do loggera.

## Logger

- Własny logger oparty na OSLog.
- Każdy wpis zaczyna się ikoną poziomu:
  - 🔍 debug
  - ℹ️ info
  - ✅ sukces
  - ⚠️ ostrzeżenie
  - ❌ błąd
- W wersji produkcyjnej logger jest całkowicie wyłączony (`#if DEBUG`).

## Testy

- Logika testowana w Swift Testing od pierwszego kroku. Każdy krok zawiera testy dla nowej lub zmienionej logiki (ViewModele, serwisy, model).
- Testy UI dopiero po ustabilizowaniu interfejsu według projektu z Figma.

## Na koniec kroku

- Krótkie podsumowanie zmian po polsku: co dodano lub zmieniono, jakie testy, co zostało poza zakresem.

## Dwie fazy każdego kroku

Każdy krok realizujemy w dwóch fazach. Specyfikacja kroku w PLAN.md mówi, która faza jest teraz wykonywana.

### 1. Faza UI

- Budujesz tylko interfejs: widoki, nawigację, komponenty.
- Elementy UI (przyciski, gesty, pola) wywołują wyłącznie wpis w loggerze, np.:

  ```swift
  AppLogger.info("UI: tapped 'Dodaj listę'")
  ```

  co w konsoli daje `ℹ️ UI: tapped 'Dodaj listę'`.
- Miejsce na właściwą logikę oznacz komentarzem z numerem kroku i opisem, co ma się tam wydarzyć:

  ```swift
  // TODO(step-1): utworzyć nową listę w serwisie danych i przejść do jej detali
  ```

- Kod zawsze się kompiluje. Nie zostawiaj zakomentowanego kodu.

### 2. Faza logiki

- Zaczynasz ją dopiero wtedy, gdy użytkownik przetestował fazę UI i wyraźnie polecił przejście dalej.
- Usuwasz logi `UI: …` i komentarze `TODO(step-X)` danego kroku, podpinasz właściwe akcje (ViewModel, serwisy) i dodajesz testy logiki.
