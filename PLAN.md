# MyShoppingList – plan i opis aplikacji

30.11.2026 · Krzysztof

## Cel i opis

MyShoppingList to prosta aplikacja na urządzenia Apple do list zakupów, której dane są zapisywane między sesjami i synchronizowane przez iCloud. Listy mogą być prywatne albo udostępniane innym osobom, głównie rodzinie, z różnymi poziomami uprawnień.

Czym ma się wyróżniać:

- Szybkie dodawanie i odhaczanie pozycji, także jedną ręką w sklepie.
- Działanie offline, synchronizacja w tle przez iCloud.
- Wspólne listy bez zakładania kont i bez własnego serwera.
- Sublisty, np. lista „Zakupy” z sublistami „Lidl”, „Biedronka”, „Auchan”, „Intermarche”.

## Ustalenia z 30.11.2026

| Temat | Ustalenie |
| --- | --- |
| Platforma | Tylko ekosystem Apple. Android i web nie są planowane. |
| Minimalny system | iOS 27.0 |
| Dane i synchronizacja | CloudKit: Core Data + NSPersistentCloudKitContainer, współdzielenie przez CKShare. |
| Etapy platform | v1 iPhone (bez wsparcia modelu „Duo”), v2 Apple Watch, v3 iPad + Mac (aplikacja z iPada), v4 widżety. CarPlay nie jest planowany. |
| Listy | Wiele list, prywatne i udostępniane. |
| Sublisty | Jeden poziom zagnieżdżenia (lista główna → sublisty). |
| Udostępnianie | Udostępnia się tylko listę główną, razem z jej sublistami. |
| Uprawnienia | Tylko odczyt / odhaczanie / pełna edycja. CKShare zna tylko odczyt i odczyt-zapis, więc poziom „odhaczanie” egzekwuje aplikacja. |
| Odhaczona pozycja | Zostaje na swoim miejscu, wyszarzona. W przyszłości warianty do wyboru (np. przenoszenie na dół, ukrywanie). |
| Pozycja w v1 | Tylko nazwa. Później: ilość, notatka, zdjęcie. |
| Języki | Angielski i polski od początku, String Catalog. |
| Dystrybucja | TestFlight, potem App Store. Aplikacja darmowa. |
| Kod | Git + prywatne repozytorium GitHub (Krzysztof tworzy je sam, potem podłączamy do projektu). Większość kodu pisze AI małymi etapami, każdy etap jako osobny PR do przeglądu; część kodu Krzysztof pisze sam. |
| Kolejność prac | Najpierw działający prototyp aplikacji, potem projekt UI w Figma i  jego implementacja. |
| Ekran startowy | Minimum 1 s, potem czeka na zakończenie synchronizacji. |
| Kolejność list | Listy główne w kolejności ręcznej – użytkownik zmienia ją, przeciągając listy; nowa lista trafia na koniec. Sublisty tak samo – przeciąganie przycisków na pasku sublist. Na razie bez żadnego sortowania. |
| Usuwanie listy głównej | Po potwierdzeniu usuwa listę razem z sublistami i pozycjami. Przy liście udostępnionej ostrzeżenie, że zniknie też u innych uczestników. |
| Lista w v1 | Tylko nazwa. Ikona i kolor w kolejnym etapie, razem z projektem w Figma. |
| Autor zmian | Model danych od początku zapisuje, kto i kiedy dodał oraz odhaczył pozycję. Wyświetlanie (np. „dodała Ania”, „kupił Tomek, 14:20”) odłożone na później. |
| Powiadomienia | W v1 bez powiadomień. Powiadomienia o zmianach na listach udostępnionych w etapie współdzielenia. |
| Testy | Testy logiki w Swift Testing od pierwszego etapu, każdy PR z testami. Testy UI po ustabilizowaniu UI z Figma. |
| Wygląd i dostępność | Tryb ciemny, dopracowanie wyglądu i dostępność (accessibility) na później, po projekcie UI w Figma. |
| Instrukcja dla agenta | Zasady pisania kodu dla agenta Claude w Xcode są w CLAUDE.md. |

## Użytkownicy

| Kto | Potrzeba |
| --- | --- |
| Właściciel listy | Tworzy listy i sublisty, dodaje i odhacza pozycje, ma je na wszystkich swoich urządzeniach, udostępnia listy innym i nadaje im poziom dostępu |
| Uczestnik listy | Dołącza do listy przez zaproszenie; widzi ją, odhacza pozycje lub edytuje, zależnie od nadanego poziomu dostępu (odczyt / odhaczanie / pełna edycja) |

Nie rozróżniamy członków rodziny i innych osób: każdego zaprasza się do listy tak samo (CKShare), a jego możliwości zależą wyłącznie od nadanego poziomu dostępu. Family Sharing nie daje dostępu do danych aplikacji, więc nie ma dla rodziny osobnej ścieżki.

Wymaganie: każdy uczestnik ma konto Apple i iCloud.

## Ekrany prototypu aplikacji

Prototyp ma trzy główne ekrany. Wygląd zostanie dopracowany w Figma; na tym etapie liczy się nawigacja i logika.

### 1. Ekran startowy

- Pokazywany co najmniej 1 sekundę, a potem do zakończenia synchronizacji.
- Miejsce na synchronizację oraz pobranie ustawień i danych, które będą potrzebne w dalszej części aplikacji.
- Po zakończeniu przygotowania przechodzi do ekranu list albo od razu do detali listy (logika poniżej).
- **Sprawdzenie konta iCloud.** Bez konta nie ma synchronizacji, więc ekran startowy sprawdza, czy użytkownik jest zalogowany. Przy CloudKit aplikacja nie ma własnego logowania: sprawdza status konta iCloud (`CKContainer.accountStatus`).
  - Konto dostępne: aplikacja przechodzi dalej i synchronizuje dane.
  - Brak konta, iCloud wyłączony dla aplikacji albo konto ograniczone: informacja, że synchronizacja i udostępnianie nie będą działać, wskazówka, jak włączyć iCloud (Ustawienia → [imię i nazwisko] → iCloud), oraz przycisk „Kontynuuj bez synchronizacji”. Dane zostają wtedy tylko na tym urządzeniu.
  - Aplikacja reaguje też na zmianę konta w trakcie działania (powiadomienie `CKAccountChanged`).
  - W prototypie (etap 1) jest tylko zaślepka tej kontroli; prawdziwe sprawdzenie dochodzi w etapie 3.
- **Ładowanie danych.** Równolegle ze sprawdzeniem konta ekran startowy ładuje lokalny magazyn danych (od etapu 2).
  - Gdy się nie uda: alert „Nie można wczytać list” z przyciskami „Spróbuj ponownie” i „Zacznij od nowa”; alert iCloud nie jest wtedy pokazywany.
  - „Zacznij od nowa” wymaga potwierdzenia. Uszkodzony magazyn nie jest kasowany, tylko odsuwany jako kopia zapasowa, a aplikacja startuje bez list.
- Gdy synchronizacja się przedłuża albo nie ma internetu, ekran startowy czeka na pierwsze pobranie z iCloud najwyżej 3 s (ustalone 29.12.2026); późniejsze zmiany odświeżają ekrany na bieżąco.

### 2. Ekran z listami

- **Brak list:** użytkownik może tu utworzyć pierwszą listę i jej sublisty.
- **Dokładnie jedna lista:** ekran jest pomijany, aplikacja od razu pokazuje tę listę.
- **Kilka list:** użytkownik może oznaczyć jedną listę jako „otwieraną automatycznie”. Jeśli to zrobi, po uruchomieniu od razu pokazuje się ta lista; jeśli nie, po uruchomieniu widać ekran z dostępnymi listami.
- Z detali listy zawsze da się wrócić do ekranu list.
- Listy są wyświetlane w kolejności ręcznej (`sortOrder`); nowa lista trafia na koniec. Kolejność zmienia się przeciągnięciem listy (przytrzymanie wiersza) i jest zapisywana. Bez sortowania.
- Lista ma w v1 tylko nazwę; ikona i kolor dojdą razem z projektem w Figma.
- Usunięcie listy głównej wymaga potwierdzenia i usuwa ją razem z sublistami i pozycjami. Przy liście udostępnionej potwierdzenie ostrzega, że lista zniknie też u innych uczestników.

Logika po ekranie startowym:

| Stan | Co się pokazuje |
| --- | --- |
| 0 list | Ekran list z zachętą do utworzenia pierwszej listy |
| 1 lista | Detale tej listy |
| Kilka list, jest lista domyślna | Detale listy domyślnej |
| Kilka list, brak listy domyślnej | Ekran list |

### 3. Ekran z detalami listy

- Otwierany dotknięciem listy na ekranie list; dane listy są przekazywane z ekranu list.
- Tytuł ekranu to nazwa listy z licznikiem pozycji w formacie „(nieodhaczone z wszystkich)”, np. „Zakupy (2 z 10)”, po angielsku „Zakupy (2 of 10)”.
  - Gdy żadna sublista nie jest wybrana, licznik sumuje pozycje listy głównej i wszystkich jej sublist.
  - Gdy wybrana jest sublista, licznik dotyczy tylko jej pozycji.
  - Gdy liczone pozycje nie istnieją (pusta lista albo pusta wybrana sublista), tytuł pokazuje samą nazwę listy, bez licznika.
  - Licznik zmienia się od razu po dodaniu, odhaczeniu lub usunięciu pozycji.
- Domyślnie pokazuje pozycje listy głównej (w v1 tylko nazwa); odhaczona pozycja zostaje na miejscu, wyszarzona.
- Gdy lista nie ma pozycji, w miejscu listy pozycji pokazuje się grafika (komponent `EmptyListPlaceholder`; roboczo ikona, docelowa grafika z projektem w Figma).
- Na dole ekranu, pod listą pozycji, przewijany poziomo pasek z przyciskami sublist. Dotknięcie przycisku sublisty zastępuje pozycje listy głównej pozycjami tej sublisty (bez przechodzenia na nowy ekran).
  - Wybrana sublista jest wyróżniona kolorem przycisku. Naraz wybrana jest co najwyżej jedna sublista: dotknięcie innej wygasza poprzednią i wyróżnia nową.
  - Gdy wybrana sublista nie ma pozycji, pokazuje się `EmptyListPlaceholder`.
  - Ponowne dotknięcie wybranej sublisty odznacza ją i przywraca pozycje listy głównej.
- Na końcu paska okrągły przycisk „+” tworzący nową sublistę. Jeśli lista nie ma sublist, pasek zawiera tylko ten przycisk.
  - Dotknięcie „+” pokazuje alert z polem na nazwę, tak jak przy dodawaniu listy na ekranie list. Nowa sublista trafia na koniec paska; pusta nazwa (same spacje) jest pomijana.
- Sublista nie może mieć własnych sublist (jeden poziom).
- Sublisty są wyświetlane w kolejności ręcznej (`sortOrder`); nowa sublista trafia na koniec. Kolejność zmienia się przeciągnięciem przycisku sublisty (przytrzymanie) i jest zapisywana. Bez sortowania.
- Sposób dodawania, usuwania i odhaczania pozycji zostanie doprecyzowany przy projektowaniu UI.

## Funkcje v1 (iPhone)

- [ ] Ekran startowy, ekran list, ekran detali listy z nawigacją
- [ ] Tworzenie, zmiana nazwy i usuwanie list i sublist (jeden poziom)
- [ ] Lista otwierana automatycznie (domyślna) i pomijanie ekranu list
- [ ] Dodawanie, odhaczanie (wyszarzenie) i usuwanie pozycji; pozycja = nazwa
- [ ] Zmiana kolejności pozycji, list głównych i sublist
- [ ] Trwały zapis lokalny i działanie offline
- [x] Synchronizacja przez iCloud między urządzeniami tego samego konta
- [ ] Udostępnianie listy głównej (CKShare) z uprawnieniami: odczyt / odhaczanie / pełna edycja
- [ ] Polski i angielski (String Catalog)
- [ ] Dystrybucja przez TestFlight

Bez powiadomień w v1, poza etapem współdzielenia (patrz etap 6).

Później (poza v1): ilość, notatka i zdjęcie pozycji; ikona i kolor listy (razem z projektem w Figma); sortowanie list i sublist; wyświetlanie, kto i kiedy dodał lub odhaczył pozycję; warianty zachowania odhaczonych pozycji; kategorie / działy sklepu; podpowiedzi z historii; Siri / App Intents; tryb ciemny i dostępność (po projekcie w Figma).

## Etapy implementacji v1

Każdy etap to mały, osobny PR do przeglądu. Kolejny etap zaczynamy po scaleniu poprzedniego. Kolejność ustalona 30.11.2026: najpierw prototyp bez zapisu, potem zapis lokalny, potem iCloud. Każdy krok opisujemy przed rozpoczęciem według szablonu z sekcji „Szablon specyfikacji kroku”.

Testy: od etapu 1 każdy PR zawiera testy logiki w Swift Testing. Testy UI dochodzą dopiero po ustabilizowaniu interfejsu z Figma.

| # | Etap | Zakres | Gotowe, gdy |
| --- | --- | --- | --- |
| 1 | Prototyp bez zapisu danych | Projekt Xcode (iOS 27, SwiftUI), trzy ekrany: startowy, lista list, detale listy; nawigacja; logika startu (0 / 1 / kilka list, lista domyślna); tworzenie i usuwanie list, sublist i pozycji, odhaczanie; wszystko tylko w pamięci; zaślepka sprawdzenia konta iCloud na ekranie startowym (minimum 1 s); String Catalog PL/EN; testy logiki (Swift Testing); krótki README.md (opis, wymagania: Xcode z SDK iOS 27, uruchomienie, odnośnik do PLAN.md) | Aplikacja uruchamia się na iPhonie/symulatorze, da się przejść przez wszystkie ekrany; po zamknięciu dane znikają |
| 2 | Zapis lokalny | Model Core Data, listy, sublisty, pozycje, lista domyślna; zapis między uruchomieniami | Dane przetrwają zamknięcie aplikacji; testy zapisu przechodzą |
| 3 | Synchronizacja iCloud | Baza prywatna CloudKit; ekran startowy sprawdza status konta iCloud (`CKContainer.accountStatus`), przy braku konta informuje i pozwala kontynuować bez synchronizacji; ekran startowy pokazuje się co najmniej 1 s i czeka na zakończenie synchronizacji | Zmiany widać na dwóch urządzeniach tego samego konta |
| – | Projekt UI w Figma | Krzysztof projektuje wygląd na bazie działającego prototypu; ustalamy sposób dodawania, usuwania i odhaczania pozycji | Zatwierdzone projekty ekranów |
| 4 | Pozycje wg projektu | Dodawanie, odhaczanie (wyszarzenie), usuwanie, zmiana kolejności zgodnie z Figma; zmiana nazwy list i sublist | Pełna obsługa pozycji offline |
| 5 | Wygląd wg Figma | Dopasowanie trzech ekranów do projektu; ikona i kolor listy; testy UI | Ekrany zgodne z projektem |
| 6 | Udostępnianie | CKShare listy głównej z sublistami, zaproszenia, uprawnienia odczyt / odhaczanie / pełna edycja (egzekwowane w aplikacji); ostrzeżenie przy usuwaniu listy udostępnionej; powiadomienia o zmianach na listach udostępnionych (subskrypcje CloudKit i powiadomienia push, bez własnego serwera) | Druga osoba dołącza i ma właściwe uprawnienia |
| 7 | TestFlight | Konto Apple Developer, ikona, podpisywanie, pierwsza wersja testowa | Build dostępny w TestFlight |

### Szablon specyfikacji kroku

Przed rozpoczęciem każdego kroku spisujemy jego specyfikację w tym formacie (agent pisze kod tylko w jej zakresie, patrz CLAUDE.md):

```markdown
### Krok N: <nazwa>

**Cel:** jedno-dwa zdania, po co jest ten krok.

**Faza:** UI / logika (patrz „Dwie fazy każdego kroku” w CLAUDE.md)

**Zakres**
- Wchodzi: …
- Nie wchodzi: …

**Pliki do utworzenia / zmiany**
- `Folder/Plik.swift` – co zawiera lub co się zmienia

**Oczekiwane zachowanie**
- Co użytkownik widzi i może zrobić po tym kroku.

**Testy**
- Jakie testy logiki (Swift Testing) dochodzą lub się zmieniają.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] …
```

### Krok 2: Detale listy i nawigacja z ekranu list

**Cel:** dotknięcie listy na ekranie list otwiera nowy ekran z detalami tej listy.

**Faza:** UI (patrz „Dwie fazy każdego kroku” w CLAUDE.md)

**Zakres**
- Wchodzi: nawigacja z ekranu list do detali (`NavigationLink` + `navigationDestination`, powrót standardowym przyciskiem i gestem); ekran detali z tytułem (nazwa listy) i pozycjami listy głównej; grafika w miejscu pustej listy pozycji; przewijany poziomo pasek sublist na dole ekranu z okrągłym przyciskiem „+” na końcu; dane listy przekazywane z ekranu list.
- Nie wchodzi: wczytywanie listy z `ListsDataService`; zastępowanie pozycji pozycjami wybranej sublisty i tworzenie sublisty (krok 3, przyciski tylko logują); dodawanie, odhaczanie i usuwanie pozycji; automatyczne otwieranie detali po starcie (1 lista / lista domyślna).

**Pliki do utworzenia / zmiany**
- `Screens/ListDetail/ListDetailView.swift` – ekran detali: pozycje albo `EmptyListPlaceholder`, pasek sublist.
- `Screens/ListDetail/ListDetailViewModel.swift` – przekazana lista, wyświetlane pozycje i sublisty, akcje przycisków (na razie log `UI: …` i `TODO(step-3)`).
- `Core/UIComponents/EmptyListPlaceholder.swift` – grafika pustej listy (roboczo ikona SF Symbols).
- `Core/UIComponents/CircleAddButton.swift` – okrągły przycisk „+”, wspólny dla ekranu list i detali.
- `Screens/Lists/ListsView.swift` – wiersz listy jako `NavigationLink`, `navigationDestination` do detali, przycisk dodawania przez `CircleAddButton`.
- `Screens/Lists/ListsViewModel.swift` – `makeListDetailViewModel(for:)` zamiast `selectList(_:)`.
- `Localizable.xcstrings` – `emptyListPlaceholder.label`, `listDetail.addSublist` (EN, PL).

**Oczekiwane zachowanie**
- Dotknięcie listy otwiera jej detale z nazwą w tytule i pozycjami listy głównej; odhaczone pozycje są wyszarzone.
- Lista bez pozycji pokazuje grafikę zamiast listy pozycji.
- Na dole ekranu przyciski sublist i „+”; ich dotknięcie tylko zapisuje wpis w loggerze.
- Przycisk „wstecz” i gest krawędzi wracają do ekranu list.

**Testy**
- W fazie logiki: `ListDetailViewModel` pokazuje pozycje i sublisty przekazanej listy; `ListsViewModel.makeListDetailViewModel(for:)` przekazuje wybraną listę.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Z ekranu list da się przejść do detali każdej listy i wrócić

### Krok 3: Wybór sublisty w detalach listy

**Cel:** dotknięcie nazwy sublisty na pasku na dole ekranu detali pokazuje pozycje tej sublisty zamiast pozycji listy głównej.

**Faza:** UI i logika (wybór sublisty to tylko stan ekranu w ViewModelu, bez serwisów)

**Zakres**
- Wchodzi: wybór sublisty dotknięciem jej przycisku na pasku; wyróżnienie wybranej sublisty kolorem (szkło w kolorze akcentu); najwyżej jedna wybrana sublista; pozycje wybranej sublisty w miejscu pozycji listy głównej; `EmptyListPlaceholder` dla pustej sublisty; odznaczenie ponownym dotknięciem i powrót do pozycji listy głównej; testy logiki.
- Nie wchodzi: tworzenie nowej sublisty przyciskiem „+” (nadal tylko log); dodawanie, odhaczanie i usuwanie pozycji; zapamiętywanie wybranej sublisty po wyjściu z ekranu.

**Pliki do utworzenia / zmiany**
- `Screens/ListDetail/ListDetailViewModel.swift` – `selectedSublistID`, `isSelected(_:)`, `sublistTapped(_:)` przełącza wybór; `items` zwraca pozycje wybranej sublisty albo listy głównej.
- `Screens/ListDetail/ListDetailView.swift` – przycisk wybranej sublisty ze stylem `.glass(.regular.tint(.accentColor))`.
- `MyListTests/ListDetailViewModelTests.swift` – testy wyboru sublisty.

**Oczekiwane zachowanie**
- Po otwarciu detali żadna sublista nie jest wybrana, widać pozycje listy głównej.
- Dotknięcie sublisty wyróżnia jej przycisk i pokazuje jej pozycje (albo grafikę pustej listy).
- Dotknięcie innej sublisty przenosi wyróżnienie i pokazuje jej pozycje.
- Ponowne dotknięcie wybranej sublisty usuwa wyróżnienie i przywraca pozycje listy głównej.

**Testy**
- `ListDetailViewModel`: bez wyboru pokazuje pozycje listy głównej; wybór sublisty pokazuje jej pozycje; wybór innej sublisty zmienia wybór; ponowne dotknięcie odznacza; pusta sublista daje pustą listę pozycji.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Wybór, zmiana i odznaczenie sublisty działają zgodnie z opisem

### Krok 4: Tworzenie sublisty

**Cel:** przycisk „+” na pasku sublist w detalach listy tworzy nową sublistę, w ten sam sposób jak dodawanie listy na ekranie list.

**Faza:** UI i logika (wzorem dodawania listy, które ma już obie fazy)

**Zakres**
- Wchodzi: alert z polem na nazwę po dotknięciu „+”; utworzenie sublisty w `ListsDataService` i dopisanie jej na koniec paska; pominięcie pustej nazwy; nazwa bez spacji na brzegach; przy błędzie serwisu sublisty się nie zmieniają, a szczegóły trafiają do loggera; testy logiki.
- Nie wchodzi: zmiana nazwy i usuwanie sublisty; automatyczny wybór nowej sublisty; alert z informacją o błędzie dla użytkownika.

**Pliki do utworzenia / zmiany**
- `Core/Services/ListsDataService.swift` – `createSublist(name:listID:)`; dla nieistniejącej listy błąd `listNotFound`.
- `Screens/ListDetail/ListDetailViewModel.swift` – serwis list wstrzykiwany przez `init`; `isNewSublistAlertPresented`, `newSublistName`, `addSublistTapped()`, `createSublist()`.
- `Screens/ListDetail/ListDetailView.swift` – alert nowej sublisty (pole nazwy, „Anuluj”, „Dodaj”).
- `Screens/Lists/ListsViewModel.swift` – `makeListDetailViewModel(for:)` przekazuje serwis list.
- `Localizable.xcstrings` – `newSublistAlert.title`, `newSublistAlert.namePlaceholder`, `newSublistAlert.add` (EN, PL).
- `MyListTests/ListDetailViewModelTests.swift`, `MyListTests/ListsDataServiceImpTests.swift`, `MyListTests/ListsViewModelTests.swift` – testy i zaślepki serwisu.

**Oczekiwane zachowanie**
- Dotknięcie „+” pokazuje alert „Nowa sublista” z pustym polem nazwy.
- „Dodaj” z niepustą nazwą dopisuje sublistę na koniec paska; „Anuluj” zamyka alert bez zmian.
- Po powrocie do ekranu list i ponownym otwarciu tej samej listy nowa sublista nadal jest widoczna (do zamknięcia aplikacji).

**Testy**
- `ListsDataServiceImp`: sublista dopisana na koniec sublist wskazanej listy, inne listy bez zmian; nieistniejąca lista rzuca `listNotFound`.
- `ListDetailViewModel`: „+” pokazuje pusty alert; utworzenie dopisuje sublistę z przyciętą nazwą w ViewModelu i serwisie; pusta nazwa nic nie robi; błąd serwisu zostawia sublisty bez zmian.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Nowa sublista pojawia się na pasku i zostaje po powrocie do listy

### Krok CD1: Model Core Data i PersistenceController

**Cel:** przygotować stos Core Data (model, encje, kontener), na którym serwis list będzie zapisywał dane.

**Faza:** logika (bez zmian w UI)

**Zakres**
- Wchodzi: model `MyList.xcdatamodeld` z encjami `ShoppingListEntity` i `ShoppingItemEntity` zgodnie z „Modelem danych” (relacje lista ↔ sublisty i lista ↔ pozycje z odwrotnościami i usuwaniem kaskadowym, atrybuty opcjonalne lub z wartością domyślną, indeksy po `id`, bez ograniczeń unikalności); konwersja encji na `ShoppingList` i `ShoppingItem`; `PersistenceController` z `NSPersistentCloudKitContainer` (synchronizacja wyłączona), magazyn na dysku albo w pamięci, śledzenie historii zmian, konteksty w tle; wstawianie list do testów i podglądów; testy.
- Nie wchodzi: podpięcie serwisu list (krok CD2); ładowanie magazynu przy starcie (krok CD3); synchronizacja iCloud (etap 3).

**Pliki do utworzenia / zmiany**
- `Core/Persistence/MyList.xcdatamodeld` – model danych.
- `Core/Persistence/ShoppingListEntity.swift`, `Core/Persistence/ShoppingItemEntity.swift` – encje i `toModel()`.
- `Core/Persistence/PersistenceController.swift` – kontener, `loadStores()`, `newBackgroundContext()`, `insert(_:)`.
- `Core/Persistence/PersistenceError.swift` – `storeLoadFailed`, `saveFailed`.
- `MyListTests/PersistenceControllerTests.swift` – testy.

**Oczekiwane zachowanie**
- Brak zmian widocznych dla użytkownika.

**Testy**
- `PersistenceController`: zapisane listy z sublistami i pozycjami wracają bez zmian; usunięcie listy usuwa kaskadowo sublisty i pozycje.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą

### Krok CD2: Serwis list na Core Data

**Cel:** `ListsDataServiceImp` zapisuje i odczytuje listy, sublisty i pozycje w Core Data zamiast w pamięci.

**Faza:** logika

**Zakres**
- Wchodzi: wszystkie operacje `ListsDataService` na magazynie Core Data, każda w nowym kontekście w tle; na zewnątrz tylko struktury `ShoppingList` i `ShoppingItem`; błąd zapisu jako `ListsDataServiceError.saveFailed`; serwis dla podglądów na magazynie w pamięci; dostosowanie testów.
- Nie wchodzi: magazyn na dysku w aplikacji – do kroku CD3 aplikacja używa magazynu w pamięci (`TODO(step-CD3)`); lista domyślna.

**Pliki do utworzenia / zmiany**
- `Core/Services/ListsDataService.swift` – implementacja na `PersistenceController`.
- `Core/Services/ListsDataServiceError.swift` – `saveFailed`.
- `Core/Persistence/ListsDataServiceImp+Preview.swift` – serwis z przykładowymi listami dla podglądów.
- `MyApp.swift`, widoki z `#Preview` – serwis podglądowy.
- `MyListTests/…` – testy serwisu i zaślepki.

**Oczekiwane zachowanie**
- Aplikacja działa jak dotąd; dane nadal znikają po zamknięciu (magazyn w pamięci).

**Testy**
- `ListsDataServiceImp`: wszystkie operacje na listach, sublistach i pozycjach na magazynie w pamięci, w tym błędy `listNotFound`, `sublistNotFound`, `itemNotFound`.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą

### Krok CD3: Magazyn na dysku ładowany na ekranie startowym

**Cel:** dane przetrwają zamknięcie aplikacji; magazyn ładuje się na ekranie startowym, a błąd ładowania nie blokuje aplikacji.

**Faza:** UI i logika

**Zakres**
- Wchodzi: jeden `PersistenceController` na dysku tworzony w `MyApp` i wstrzykiwany do serwisów; ładowanie magazynu w `StartupService` poza wątkiem głównym, równolegle ze sprawdzeniem konta iCloud; przejście do list dopiero po załadowaniu danych; alert błędu ładowania („Spróbuj ponownie”, „Zacznij od nowa”) i pytanie o potwierdzenie rozpoczęcia od nowa; odsunięcie uszkodzonego magazynu (z plikami `-wal` i `-shm`) jako kopii `-damaged-<czas>` i start z pustym magazynem; testy.
- Nie wchodzi: odzyskiwanie danych z kopii; czyszczenie historii zmian; synchronizacja iCloud (etap 3); lista domyślna.

**Pliki do utworzenia / zmiany**
- `Core/Persistence/PersistenceController.swift` – `init(storeURL:)`, ponowne `loadStores()` bez skutku po załadowaniu, `resetStores()`.
- `Core/Persistence/PersistenceError.swift` – `storeResetFailed`.
- `Core/Services/StartupService.swift` – `loadData()`, `resetData()`.
- `Core/Services/StartupServiceError.swift` – `dataLoadFailed`, `dataResetFailed`.
- `Screens/Root/RootViewModel.swift` – ładowanie danych w `start()`, `retryDataLoad()`, `startOverTapped()`, `cancelStartOver()`, `confirmStartOver()`.
- `Screens/Root/RootView.swift` – alert błędu ładowania i alert potwierdzenia; podgląd „Data load failed”.
- `MyApp.swift` – tworzenie serwisów na wspólnym `PersistenceController`.
- `Localizable.xcstrings` – `dataLoadAlert.title`, `dataLoadAlert.message`, `dataLoadAlert.retry`, `dataLoadAlert.startOver`, `resetDataAlert.title`, `resetDataAlert.message`, `resetDataAlert.startOver` (EN, PL).
- `MyListTests/PersistenceControllerTests.swift`, `MyListTests/StartupServiceImpTests.swift`, `MyListTests/RootViewModelTests.swift` – testy.

**Oczekiwane zachowanie**
- Listy, sublisty i pozycje zostają po zamknięciu i ponownym uruchomieniu aplikacji.
- Przy błędzie ładowania aplikacja zostaje na ekranie startowym z alertem „Nie można wczytać list”.
- „Spróbuj ponownie” powtarza start; „Zacznij od nowa” pyta o potwierdzenie, a po nim przechodzi do pustego ekranu list (albo alertu iCloud); „Anuluj” wraca do alertu błędu.

**Testy**
- `PersistenceController`: dane zapisane na dysku odczytuje nowy kontroler; ponowne ładowanie zachowuje magazyn; uszkodzony plik nie ładuje się, a `resetStores()` odsuwa go i daje pusty, działający magazyn.
- `StartupServiceImp`: ładowanie magazynu w pamięci się udaje; błąd ładowania i odsuwania zamienia się na `dataLoadFailed` i `dataResetFailed`.
- `RootViewModel`: przejście do list albo alert iCloud po załadowaniu danych; alert danych bez alertu iCloud przy błędzie; ponowienie; rozpoczęcie od nowa (potwierdzenie, anulowanie, sukces, błąd).

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Dane zostają po ponownym uruchomieniu aplikacji
- [ ] Alert błędu i „Zacznij od nowa” działają na symulatorze (podgląd „Data load failed”)

### Krok iC0: Konfiguracja iCloud w Xcode i portalu (ręcznie)

**Cel:** aplikacja ma uprawnienia do kontenera CloudKit i może dostawać ciche powiadomienia o zmianach.

**Zakres**
- Wchodzi: capability iCloud (CloudKit, kontener `iCloud.pl.24abc.MyShoppingList`); Background Modes → Remote notifications; usunięcie zbędnego klucza `com.apple.developer.aps-environment` z entitlements (na iOS wystarcza `aps-environment`).

**Kryteria „gotowe”**
- [x] Kontener widoczny w CloudKit Console (pusty)
- [x] `UIBackgroundModes` zawiera `remote-notification`
- [x] Projekt się buduje

### Krok iC1: Włączenie synchronizacji w `PersistenceController`

**Cel:** dane zapisane na jednym telefonie trafiają do prywatnej bazy CloudKit i są pobierane na drugi telefon tego samego konta.

**Faza:** logika (krok nie zmienia UI)

**Zakres**
- Wchodzi: parametr `isCloudSyncEnabled` w `PersistenceController` (ustawia `NSPersistentCloudKitContainerOptions` z identyfikatorem kontenera albo zostawia `nil`); identyfikator kontenera w jednej stałej, używanej też przez `StartupServiceImp` zamiast `CKContainer.default()`; autor transakcji i polityka scalania także dla `viewContext`; w DEBUG jednorazowe `initializeCloudKitSchema()` uruchamiane argumentem `-initializeCloudKitSchema`; `MyApp` tworzy magazyn z synchronizacją; testy, podglądy i magazyn w pamięci bez synchronizacji.
- Nie wchodzi: wybór synchronizacji zależny od konta iCloud i „Kontynuuj bez synchronizacji” (krok iC2 – do tego czasu bez konta synchronizacja po cichu nie działa); odświeżanie ekranów po zmianach z innego urządzenia (krok iC3 – zmiany widać po ponownym uruchomieniu aplikacji); czekanie na synchronizację na ekranie startowym (krok iC4); usuwanie duplikatów (krok iC5).

**Pliki do utworzenia / zmiany**
- `Core/Persistence/CloudKitConfiguration.swift` – identyfikator kontenera CloudKit.
- `Core/Persistence/PersistenceController.swift` – `isCloudSyncEnabled`, opcje CloudKit, ustawienia `viewContext`, `initializeCloudKitSchema()` w DEBUG.
- `Core/Services/StartupService.swift` – status konta z kontenera o identyfikatorze ze stałej.
- `MyApp.swift` – magazyn z synchronizacją, inicjalizacja schematu przy argumencie uruchomienia.
- `MyListTests/PersistenceControllerTests.swift` – testy.

**Oczekiwane zachowanie**
- Lista utworzona na iPhonie A pojawia się na iPhonie B po ponownym uruchomieniu aplikacji na B.
- W CloudKit Console (Development, baza prywatna) są typy rekordów `CD_ShoppingListEntity` i `CD_ShoppingItemEntity`.

**Testy**
- `PersistenceController`: bez synchronizacji opis magazynu nie ma opcji CloudKit; z synchronizacją ma opcje z identyfikatorem kontenera; magazyn w pamięci zawsze bez synchronizacji.

**Kryteria „gotowe”**
- [x] Projekt się buduje bez ostrzeżeń
- [x] Testy przechodzą
- [x] Typy rekordów widoczne w CloudKit Console
- [x] Lista z iPhone 11 (KL) widoczna na iPhone (KL) po ponownym uruchomieniu

### Krok iC2: Synchronizacja zależna od konta iCloud

**Cel:** magazyn jest synchronizowany tylko wtedy, gdy konto iCloud jest dostępne; bez konta dane zostają na urządzeniu.

**Faza:** logika (krok nie zmienia UI)

**Zakres**
- Wchodzi: o synchronizacji decyduje status konta w chwili ładowania magazynu (opcje CloudKit trzeba ustawić przed `loadPersistentStores`), więc ekran startowy najpierw sprawdza konto, a potem ładuje magazyn z synchronizacją albo bez; tak samo „Zacznij od nowa”; błąd sprawdzenia konta = start bez synchronizacji; `PersistenceController` przyjmuje decyzję o synchronizacji przy ładowaniu, a nie w `init`; testy.
- Decyzja (29.12.2026): gdy użytkownik zaloguje się do iCloud w trakcie sesji (po „Kontynuuj bez synchronizacji” albo po powrocie z Ustawień), synchronizacja rusza przy następnym uruchomieniu aplikacji; lokalne dane trafiają wtedy do iCloud.
- Nie wchodzi: reakcja na zmianę lub wylogowanie konta w trakcie sesji (`CKAccountChanged`); odświeżanie ekranów po zmianach z innego urządzenia (krok iC3); czekanie na synchronizację na ekranie startowym (krok iC4).

**Pliki do utworzenia / zmiany**
- `Core/Persistence/PersistenceController.swift` – `loadStores(isCloudSyncEnabled:)`, `resetStores(isCloudSyncEnabled:)`; magazyn w pamięci nigdy nie jest synchronizowany.
- `Core/Services/StartupService.swift` – `loadData(isCloudSyncEnabled:)`, `resetData(isCloudSyncEnabled:)`.
- `Screens/Root/RootViewModel.swift` – najpierw konto, potem dane; to samo przy „Zacznij od nowa”.
- `MyApp.swift` – kontroler bez decyzji o synchronizacji w `init`.
- `MyListTests/PersistenceControllerTests.swift`, `MyListTests/StartupServiceImpTests.swift`, `MyListTests/RootViewModelTests.swift` – testy.

**Oczekiwane zachowanie**
- Z kontem iCloud: dane synchronizują się jak w kroku iC1.
- Bez konta: alert iCloud, a po „Kontynuuj bez synchronizacji” dane zostają tylko na urządzeniu; w logach `store loaded (no sync)`.
- Po zalogowaniu do iCloud i ponownym uruchomieniu aplikacji lokalne dane pojawiają się na drugim telefonie.

**Testy**
- `PersistenceController`: opcje CloudKit tylko przy włączonej synchronizacji i magazynie na dysku; magazyn w pamięci po załadowaniu z synchronizacją nie ma opcji CloudKit.
- `StartupServiceImp`: decyzja o synchronizacji przekazywana do ładowania i odsuwania magazynu.
- `RootViewModel`: dostępne konto → ładowanie z synchronizacją; brak konta lub błąd sprawdzenia → bez synchronizacji; „Zacznij od nowa” z decyzją zależną od konta.

**Kryteria „gotowe”**
- [x] Projekt się buduje bez ostrzeżeń
- [x] Testy przechodzą
- [x] Bez konta iCloud aplikacja działa lokalnie (logi `no sync`)
- [x] Synchronizacja między telefonami działa jak po kroku iC1

### Krok iC3: Odświeżanie ekranów po zmianach z iCloud

**Cel:** zmiany zrobione na drugim telefonie pojawiają się na otwartym ekranie bez ponownego uruchamiania aplikacji.

**Faza:** logika (bez nowych elementów UI)

**Zakres**
- Wchodzi: `PersistenceController` obserwuje `NSPersistentStoreRemoteChange` i sprawdza historię zmian od ostatniego tokenu (token w pamięci, osobny dla każdego obserwatora); zdarzenie „dane zmieniły się poza aplikacją” tylko dla transakcji innego autora niż `"app"`; `ListsDataService.remoteChanges()` jako `AsyncStream<Void>`; ekran list i ekran detali nasłuchują zdarzeń i ponownie pobierają dane; w detalach: lista usunięta na innym urządzeniu → powrót do ekranu list, usunięta wybrana sublista → pozycje listy głównej, usunięta edytowana pozycja → koniec edycji; testy.
- Nie wchodzi: zapis tokenu historii między uruchomieniami (ekrany i tak pobierają dane przy starcie); czyszczenie starej historii zmian; czekanie na synchronizację na ekranie startowym (krok iC4); usuwanie duplikatów (krok iC5).

**Pliki do utworzenia / zmiany**
- `Core/Persistence/PersistenceController.swift` – `remoteChanges()`, sprawdzanie historii zmian, autor transakcji w `insert` (do testów).
- `Core/Services/ListsDataService.swift` – `remoteChanges()`.
- `Screens/Lists/ListsViewModel.swift`, `Screens/Lists/ListsView.swift` – nasłuchiwanie zmian.
- `Screens/ListDetail/ListDetailViewModel.swift`, `Screens/ListDetail/ListDetailView.swift` – nasłuchiwanie zmian, powrót po usunięciu listy.
- `MyListTests/…` – testy i zaślepki serwisu.

**Oczekiwane zachowanie**
- Lista dodana, zmieniona lub usunięta na iPhonie A pojawia się (znika) na otwartym ekranie list iPhone'a B po kilku–kilkunastu sekundach.
- Pozycja dodana lub odhaczona na A zmienia się na otwartym ekranie detali tej listy na B.
- Własne zmiany nie powodują dodatkowego odświeżania.

**Testy**
- `PersistenceController`: zmiany autora `"app"` nie są zdalne, zmiany innego autora są; strumień zgłasza zmianę zapisaną przez inny kontroler tego samego magazynu.
- `ListsViewModel`: zdarzenie zmiany → ponowne pobranie list.
- `ListDetailViewModel`: zdarzenie zmiany → ponowne pobranie listy; usunięta lista → sygnał powrotu; usunięta wybrana sublista → brak wyboru.

**Kryteria „gotowe”**
- [x] Projekt się buduje bez ostrzeżeń
- [x] Testy przechodzą
- [x] Zmiany z iPhone 11 (KL) widoczne na otwartym ekranie iPhone (KL) i odwrotnie

### Krok iC4: Ekran startowy czeka na pierwsze pobranie z iCloud

**Cel:** na nowym urządzeniu (albo po dłuższej przerwie) ekran list od razu pokazuje dane z iCloud, zamiast przez chwilę pustej listy.

**Faza:** logika (bez nowych elementów UI)

**Zakres**
- Wchodzi: `PersistenceController` przy synchronizacji obserwuje zdarzenia `NSPersistentCloudKitContainer.eventChangedNotification` od chwili ładowania magazynu: koniec pierwszego importu i błędy zdarzeń (do loggera); oczekiwanie na pierwszy import z limitem czasu; `StartupService.waitForInitialSync()` z limitem 3 s; ekran startowy czeka po załadowaniu danych przy dostępnym koncie, także po „Zacznij od nowa”; minimalny czas ekranu startowego (1 s) liczy się łącznie z oczekiwaniem; testy.
- Decyzja (29.12.2026): limit oczekiwania 3 s; po nim aplikacja pokazuje dane lokalne, a dalsze zmiany odświeżają ekrany (krok iC3).
- Nie wchodzi: wskaźnik postępu synchronizacji w UI; ponawianie przy błędach CloudKit (robi to sam kontener); usuwanie duplikatów (krok iC5).

**Pliki do utworzenia / zmiany**
- `Core/Persistence/PersistenceController.swift` – obserwacja zdarzeń CloudKit, `waitForInitialImport(timeout:)`.
- `Core/Services/StartupService.swift` – `waitForInitialSync()`.
- `Screens/Root/RootViewModel.swift` – oczekiwanie na synchronizację w `start()` i `confirmStartOver()`.
- `MyListTests/PersistenceControllerTests.swift`, `MyListTests/StartupServiceImpTests.swift`, `MyListTests/RootViewModelTests.swift` – testy.

**Oczekiwane zachowanie**
- Z kontem iCloud: ekran startowy znika po zakończeniu pierwszego pobrania (zwykle 1–3 s), najpóźniej po 3 s.
- Bez internetu: ekran startowy znika po 3 s, listy z danych lokalnych.
- Bez konta iCloud: bez oczekiwania (jak dotąd).

**Testy**
- `PersistenceController`: oczekiwanie kończy się po zdarzeniu albo po limicie czasu; bez synchronizacji kończy się od razu.
- `StartupServiceImp`: oczekiwanie z limitem 3 s.
- `RootViewModel`: oczekiwanie tylko przy dostępnym koncie i załadowanych danych; także po „Zacznij od nowa”.

**Kryteria „gotowe”**
- [x] Projekt się buduje bez ostrzeżeń
- [x] Testy przechodzą
- [x] Na telefonie z usuniętą i ponownie zainstalowaną aplikacją listy z iCloud widać od razu po ekranie startowym
- [x] W trybie samolotowym ekran startowy znika po około 3 s

### Krok iC5: Usuwanie duplikatów po synchronizacji

**Cel:** lista, sublista albo pozycja nie pojawia się dwa razy, gdy CloudKit dostarczy drugi egzemplarz tego samego obiektu (to samo `id`), np. po wylogowaniu i ponownym zalogowaniu do iCloud, kiedy kontener wysyła lokalne dane jeszcze raz.

**Faza:** logika (bez zmian w UI)

**Zakres**
- Wchodzi: `DuplicateRemover` – wyszukuje listy (także sublisty) i pozycje o tym samym `id`, zostawia jeden egzemplarz, a pozycje i sublisty pozostałych przenosi do niego przed ich usunięciem; wybór egzemplarza jest jednakowy na wszystkich urządzeniach: najmniejsza nazwa rekordu CloudKit (`recordID(for:)`), egzemplarze jeszcze niewysłane przegrywają z wysłanymi; `PersistenceController` uruchamia usuwanie po każdym zakończonym imporcie z iCloud, przed sygnałem końca pierwszego importu (ekran startowy pokazuje już dane bez duplikatów); zapis z osobnym autorem, więc otwarte ekrany się odświeżają (krok iC3); testy.
- Nie wchodzi: łączenie list o tej samej nazwie, ale różnych `id` (to różne listy); scalanie różnych wartości pól duplikatów (zostają wartości wybranego egzemplarza).

**Pliki do utworzenia / zmiany**
- `Core/Persistence/DuplicateRemover.swift` – wyszukiwanie i usuwanie duplikatów.
- `Core/Persistence/PersistenceController.swift` – uruchamianie po imporcie.
- `MyListTests/DuplicateRemoverTests.swift` – testy.

**Oczekiwane zachowanie**
- Po imporcie z duplikatami na ekranie zostaje jeden egzemplarz każdej listy, sublisty i pozycji, bez utraty pozycji.
- Oba telefony zostawiają ten sam egzemplarz.

**Testy**
- Zdublowane listy z sublistami i pozycjami → po jednym egzemplarzu, pozycje i sublisty kompletne.
- Pozycje różnych egzemplarzy listy trafiają do zachowanej listy.
- Zostaje egzemplarz o najmniejszej nazwie rekordu; niewysłany przegrywa z wysłanym.
- Bez duplikatów nic się nie zmienia.

**Kryteria „gotowe”**
- [x] Projekt się buduje bez ostrzeżeń
- [x] Testy przechodzą
- [x] Synchronizacja na telefonach działa jak po kroku iC4

### Krok iC5.1: Czyszczenie starej historii zmian

**Cel:** plik magazynu nie rośnie bez końca przez historię zmian (śledzoną od etapu 2 na potrzeby CloudKit i odświeżania ekranów, krok iC3), a usunięta historia nie psuje wykrywania zmian z iCloud.

**Faza:** logika (bez zmian w UI)

**Zakres**
- Wchodzi: `PersistenceController.purgeHistory(before:)` – usuwa transakcje starsze niż podana data, błąd trafia tylko do loggera; wywołanie przy każdym załadowaniu magazynu dla historii starszej niż `historyRetention` (90 dni); `remoteTransactions(after:)` przy błędzie odczytu historii (np. token wskazuje usuniętą historię) zgłasza zmianę i zwraca bieżący token, żeby kolejne sprawdzenia nie kończyły się tym samym błędem; testy.
- Nie wchodzi: czyszczenie zależne od daty ostatniego wysłania danych do iCloud (zdarzenie `.export`) – 90 dni to zapas, po którym kontener w najgorszym razie synchronizuje wszystko od nowa, bez utraty danych; zapis tokenu historii między uruchomieniami.
- Decyzja (29.12.2026): historia zmian przechowywana 90 dni.

**Pliki do utworzenia / zmiany**
- `Core/Persistence/PersistenceController.swift` – `historyRetention`, `purgeHistory(before:)`, wywołanie w `loadStores`, obsługa błędu w `remoteTransactions(after:)`.
- `MyListTests/PersistenceControllerTests.swift` – testy.

**Oczekiwane zachowanie**
- Po uruchomieniu aplikacji w historii nie ma transakcji starszych niż 90 dni.
- Synchronizacja i odświeżanie ekranów działają jak po kroku iC5.

**Testy**
- Transakcje sprzed podanej daty są usuwane.
- Transakcje nowsze niż podana data zostają.
- Token usuniętej historii: zmiana zgłoszona raz, kolejne sprawdzenie z nowym tokenem działa normalnie.

**Kryteria „gotowe”**
- [x] Projekt się buduje bez ostrzeżeń
- [x] Testy przechodzą
- [x] Synchronizacja na telefonach działa jak po kroku iC5

## Architektura i technologie

Decyzja: SwiftUI + Core Data z NSPersistentCloudKitContainer, z bazą prywatną i współdzieloną CloudKit. Bez własnego serwera; miejsce na dane każdy opłaca w swoim iCloud.

- **UI:** SwiftUI, iOS 27.0+.
- **Dane lokalne:** Core Data, działa offline.
- **Synchronizacja:** NSPersistentCloudKitContainer – baza prywatna (własne listy) i współdzielona (listy innych osób).
- **Współdzielenie:** CKShare na poziomie listy głównej (sublisty i pozycje wchodzą do tego samego udziału); zaproszenie wysyłane linkiem.
- **Uprawnienia:** CKShare daje tylko odczyt lub odczyt-zapis. Poziom „odhaczanie” to udział odczyt-zapis z ograniczeniem w aplikacji (zapisywana rola uczestnika, interfejs pozwala tylko odhaczać). Ograniczenie nie jest egzekwowane po stronie serwera.
- **Teksty:** String Catalog (Localizable.xcstrings), PL i EN.
- **Kod:** Git, prywatne repozytorium GitHub.

## Model danych

Model w kodzie (`Core/Models/`) to struktury wartościowe `ShoppingList` i `ShoppingItem` (`Identifiable`, `Hashable`, `Sendable`). Lista i sublista to ten sam typ; sublisty są zagnieżdżone w `sublists` listy głównej. Tylko jeden poziom: sublista nie ma własnych sublist (pilnuje aplikacja). Udostępniana jest lista główna.

| Typ | Pole | Typ Swift | Uwagi |
| --- | --- | --- | --- |
| ShoppingList | id | UUID | stałe (`let`) |
| ShoppingList | name | String |  |
| ShoppingList | createdAt | Date | stałe; listy wyświetlane według niej rosnąco |
| ShoppingList | sortOrder | Double | domyślnie 0; kolejność ręczna list głównych i sublist w ramach listy głównej (przy równych wartościach decyduje data utworzenia) |
| ShoppingList | items | [ShoppingItem] | pozycje listy |
| ShoppingList | sublists | [ShoppingList] | sublisty; tylko jeden poziom |
| ShoppingItem | id | UUID | stałe (`let`) |
| ShoppingItem | name | String | w v1 jedyne pole treści |
| ShoppingItem | sortOrder | Double | domyślnie 0; Double ułatwia wstawianie między elementy |
| ShoppingItem | createdAt | Date | stałe; kiedy dodano |
| ShoppingItem | updatedAt | Date |  |
| ShoppingItem | createdBy | String? | kto dodał (identyfikator użytkownika iCloud) |
| ShoppingItem | isChecked | Bool | domyślnie false |
| ShoppingItem | checkedAt | Date? | kiedy odhaczono; `nil`, gdy nieodhaczona |
| ShoppingItem | checkedBy | String? | kto odhaczył (identyfikator użytkownika iCloud) |

Przy przejściu na Core Data z CloudKit zagnieżdżenie zostanie odwzorowane relacjami (lista ↔ sublisty, lista ↔ pozycje, z odwrotnościami i usuwaniem kaskadowym). Wymogi CloudKit: wszystkie atrybuty opcjonalne lub z wartością domyślną, relacje opcjonalne i z odwrotnością, bez ograniczeń unikalności.

Pola createdBy, createdAt, checkedBy i checkedAt są zapisywane od początku, ale na razie nie są wyświetlane. Imiona do wyświetlania (np. „dodała Ania”) pochodzą z uczestników CKShare, więc pokazywanie ma sens dopiero po wprowadzeniu współdzielenia.

Lista otwierana automatycznie to ustawienie użytkownika, nie dane listy (patrz otwarte pytania). Ikona i kolor listy dojdą razem z projektem w Figma. Później dojdą pola pozycji: quantity, note, photo; ewentualnie encja Category.

## Otwarte pytania

- [x] **CloudKit czy Firebase?** CloudKit, tylko ekosystem Apple (30.11.2026).
- [x] **Minimalna wersja iOS?** iOS 27.0.
- [x] **iPad i Mac w pierwszej wersji?** Nie: v1 iPhone, v3 iPad + Mac.
- [x] **Ilość pozycji?** Nie w v1; pozycja to tylko nazwa.
- [x] **Odhaczone pozycje?** Zostają na miejscu, wyszarzone; warianty później.
- [x] **App Store czy prywatnie?** TestFlight, potem App Store, darmowa.
- [ ] Lista otwierana automatycznie: wspólna dla wszystkich urządzeń (iCloud) czy osobna na każdym urządzeniu?
- [x] **Czas ekranu startowego?** Minimum 1 s, potem czekanie na zakończenie synchronizacji.
- [x] **Kolejność list i sublist?** Listy główne i sublisty w kolejności ręcznej (przeciąganie); bez sortowania.
- [x] **Usuwanie listy głównej?** Po potwierdzeniu usuwa wszystko (sublisty i pozycje); przy udostępnionej ostrzeżenie.
- [x] **Ikona i kolor listy?** W v1 tylko nazwa; ikona i kolor razem z projektem w Figma.
- [x] **Kto dodał / odhaczył?** Zapisywane w modelu od początku, wyświetlanie później.
- [x] **Powiadomienia?** W v1 brak; w etapie współdzielenia powiadomienia o zmianach.
- [x] **Testy?** Swift Testing od etapu 1, testy UI po projekcie w Figma.
- [x] **Tryb ciemny i dostępność?** Po projekcie w Figma.
- [x] **Ekran startowy przy przedłużającej się synchronizacji?** Czeka na pierwsze pobranie z iCloud najwyżej 3 s, potem pokazuje dane lokalne (29.12.2026).
- [ ] Czy użytkownik, który pominął iCloud, ma dostać przypomnienie później (np. baner na ekranie list)?
- [ ] Czy udostępniona lista innej osoby może być listą otwieraną automatycznie?
- [ ] Gdzie w interfejsie wybiera się poziom uprawnień przy udostępnianiu?
- [ ] Sposób dodawania, usuwania i odhaczania pozycji (ustalimy przy projekcie w Figma).
- [ ] Nazwa i ikona aplikacji – czy „MyShoppingList” jest ostateczne?

## Roadmapa

Terminów jeszcze nie ma; kolejność jest ustalona.

| Etap | Zakres |
| --- | --- |
| 0 · Przygotowanie | PLAN.md, prywatne repozytorium GitHub, projekt Xcode |
| v1 · iPhone | Etapy implementacji 1–7 powyżej: prototyp bez zapisu, zapis lokalny, sync iCloud, pozycje i wygląd wg Figma, udostępnianie z uprawnieniami, TestFlight, potem App Store. Bez wsparcia modelu „Duo”. |
| v2 · Apple Watch | Podgląd i odhaczanie pozycji na zegarku |
| v3 · iPad + Mac | Układ na iPada; na Macu aplikacja z iPada |
| v4 · Widżety | Widżety na ekran główny / blokady |

CarPlay nie jest planowany.
