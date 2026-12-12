# MyShoppingList – plan i opis aplikacji

30.11.2026 · Krzysztof

## Cel i opis

MyShoppingList to prosta aplikacja na urządzenia Apple do list zakupów, której dane są zapisywane między sesjami i synchronizowane przez iCloud. Listy mogą być prywatne albo udostępniane innym osobom, głównie rodzinie, z różnymi poziomami uprawnień.

Czym ma się wyróżniać:

- Szybkie dodawanie i odhaczanie pozycji, także jedną ręką w sklepie.
- Działanie offline, synchronizacja w tle przez iCloud.
- Wspólne listy bez zakładania kont i bez własnego serwera.
- Pod-listy, np. lista „Zakupy” z pod-listami „Lidl”, „Biedronka”, „Auchan”, „Intermarche”.

## Ustalenia z 30.11.2026

| Temat | Ustalenie |
| --- | --- |
| Platforma | Tylko ekosystem Apple. Android i web nie są planowane. |
| Minimalny system | iOS 27.0 |
| Dane i synchronizacja | CloudKit: Core Data + NSPersistentCloudKitContainer, współdzielenie przez CKShare. |
| Etapy platform | v1 iPhone (bez wsparcia modelu „Duo”), v2 Apple Watch, v3 iPad + Mac (aplikacja z iPada), v4 widżety. CarPlay nie jest planowany. |
| Listy | Wiele list, prywatne i udostępniane. |
| Pod-listy | Jeden poziom zagnieżdżenia (lista główna → pod-listy). |
| Udostępnianie | Udostępnia się tylko listę główną, razem z jej pod-listami. |
| Uprawnienia | Tylko odczyt / odhaczanie / pełna edycja. CKShare zna tylko odczyt i odczyt-zapis, więc poziom „odhaczanie” egzekwuje aplikacja. |
| Odhaczona pozycja | Zostaje na swoim miejscu, wyszarzona. W przyszłości warianty do wyboru (np. przenoszenie na dół, ukrywanie). |
| Pozycja w v1 | Tylko nazwa. Później: ilość, notatka, zdjęcie. |
| Języki | Angielski i polski od początku, String Catalog. |
| Dystrybucja | TestFlight, potem App Store. Aplikacja darmowa. |
| Kod | Git + prywatne repozytorium GitHub (Krzysztof tworzy je sam, potem podłączamy do projektu). Większość kodu pisze AI małymi etapami, każdy etap jako osobny PR do przeglądu; część kodu Krzysztof pisze sam. |
| Kolejność prac | Najpierw działający prototyp aplikacji, potem projekt UI w Figma i  jego implementacja. |
| Ekran startowy | Minimum 1 s, potem czeka na zakończenie synchronizacji. |
| Kolejność list | Listy i pod-listy w kolejności utworzenia. Na razie bez żadnego sortowania. |
| Usuwanie listy głównej | Po potwierdzeniu usuwa listę razem z pod-listami i pozycjami. Przy liście udostępnionej ostrzeżenie, że zniknie też u innych uczestników. |
| Lista w v1 | Tylko nazwa. Ikona i kolor w kolejnym etapie, razem z projektem w Figma. |
| Autor zmian | Model danych od początku zapisuje, kto i kiedy dodał oraz odhaczył pozycję. Wyświetlanie (np. „dodała Ania”, „kupił Tomek, 14:20”) odłożone na później. |
| Powiadomienia | W v1 bez powiadomień. Powiadomienia o zmianach na listach udostępnionych w etapie współdzielenia. |
| Testy | Testy logiki w Swift Testing od pierwszego etapu, każdy PR z testami. Testy UI po ustabilizowaniu UI z Figma. |
| Wygląd i dostępność | Tryb ciemny, dopracowanie wyglądu i dostępność (accessibility) na później, po projekcie UI w Figma. |
| Instrukcja dla agenta | Zasady pisania kodu dla agenta Claude w Xcode są w CLAUDE.md. |

## Użytkownicy

| Kto | Potrzeba |
| --- | --- |
| Właściciel listy | Tworzy listy i pod-listy, dodaje i odhacza pozycje, ma je na wszystkich swoich urządzeniach, udostępnia listy innym i nadaje im poziom dostępu |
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
- Do ustalenia: co zrobić, gdy synchronizacja się przedłuża albo nie ma internetu (aplikacja ma działać offline, więc ekran nie może blokować bez końca).

### 2. Ekran z listami

- **Brak list:** użytkownik może tu utworzyć pierwszą listę i jej pod-listy.
- **Dokładnie jedna lista:** ekran jest pomijany, aplikacja od razu pokazuje tę listę.
- **Kilka list:** użytkownik może oznaczyć jedną listę jako „otwieraną automatycznie”. Jeśli to zrobi, po uruchomieniu od razu pokazuje się ta lista; jeśli nie, po uruchomieniu widać ekran z dostępnymi listami.
- Z detali listy zawsze da się wrócić do ekranu list.
- Listy są wyświetlane w kolejności utworzenia (bez sortowania).
- Lista ma w v1 tylko nazwę; ikona i kolor dojdą razem z projektem w Figma.
- Usunięcie listy głównej wymaga potwierdzenia i usuwa ją razem z pod-listami i pozycjami. Przy liście udostępnionej potwierdzenie ostrzega, że lista zniknie też u innych uczestników.

Logika po ekranie startowym:

| Stan | Co się pokazuje |
| --- | --- |
| 0 list | Ekran list z zachętą do utworzenia pierwszej listy |
| 1 lista | Detale tej listy |
| Kilka list, jest lista domyślna | Detale listy domyślnej |
| Kilka list, brak listy domyślnej | Ekran list |

### 3. Ekran z detalami listy

- Otwierany dotknięciem listy na ekranie list; dane listy są przekazywane z ekranu list.
- Domyślnie pokazuje pozycje listy głównej (w v1 tylko nazwa); odhaczona pozycja zostaje na miejscu, wyszarzona.
- Gdy lista nie ma pozycji, w miejscu listy pozycji pokazuje się grafika (komponent `EmptyListPlaceholder`; roboczo ikona, docelowa grafika z projektem w Figma).
- Na dole ekranu, pod listą pozycji, przewijany poziomo pasek z przyciskami pod-list. Dotknięcie przycisku pod-listy zastępuje pozycje listy głównej pozycjami tej pod-listy (bez przechodzenia na nowy ekran).
  - Wybrana pod-lista jest wyróżniona kolorem przycisku. Naraz wybrana jest co najwyżej jedna pod-lista: dotknięcie innej wygasza poprzednią i wyróżnia nową.
  - Gdy wybrana pod-lista nie ma pozycji, pokazuje się `EmptyListPlaceholder`.
  - Ponowne dotknięcie wybranej pod-listy odznacza ją i przywraca pozycje listy głównej.
- Na końcu paska okrągły przycisk „+” tworzący nową pod-listę. Jeśli lista nie ma pod-list, pasek zawiera tylko ten przycisk.
  - Dotknięcie „+” pokazuje alert z polem na nazwę, tak jak przy dodawaniu listy na ekranie list. Nowa pod-lista trafia na koniec paska; pusta nazwa (same spacje) jest pomijana.
- Pod-lista nie może mieć własnych pod-list (jeden poziom).
- Pod-listy są wyświetlane w kolejności utworzenia (bez sortowania).
- Sposób dodawania, usuwania i odhaczania pozycji zostanie doprecyzowany przy projektowaniu UI.

## Funkcje v1 (iPhone)

- [ ] Ekran startowy, ekran list, ekran detali listy z nawigacją
- [ ] Tworzenie, zmiana nazwy i usuwanie list i pod-list (jeden poziom)
- [ ] Lista otwierana automatycznie (domyślna) i pomijanie ekranu list
- [ ] Dodawanie, odhaczanie (wyszarzenie) i usuwanie pozycji; pozycja = nazwa
- [ ] Zmiana kolejności pozycji
- [ ] Trwały zapis lokalny i działanie offline
- [ ] Synchronizacja przez iCloud między urządzeniami tego samego konta
- [ ] Udostępnianie listy głównej (CKShare) z uprawnieniami: odczyt / odhaczanie / pełna edycja
- [ ] Polski i angielski (String Catalog)
- [ ] Dystrybucja przez TestFlight

Bez powiadomień w v1, poza etapem współdzielenia (patrz etap 6).

Później (poza v1): ilość, notatka i zdjęcie pozycji; ikona i kolor listy (razem z projektem w Figma); sortowanie list i pod-list; wyświetlanie, kto i kiedy dodał lub odhaczył pozycję; warianty zachowania odhaczonych pozycji; kategorie / działy sklepu; podpowiedzi z historii; Siri / App Intents; tryb ciemny i dostępność (po projekcie w Figma).

## Etapy implementacji v1

Każdy etap to mały, osobny PR do przeglądu. Kolejny etap zaczynamy po scaleniu poprzedniego. Kolejność ustalona 30.11.2026: najpierw prototyp bez zapisu, potem zapis lokalny, potem iCloud. Każdy krok opisujemy przed rozpoczęciem według szablonu z sekcji „Szablon specyfikacji kroku”.

Testy: od etapu 1 każdy PR zawiera testy logiki w Swift Testing. Testy UI dochodzą dopiero po ustabilizowaniu interfejsu z Figma.

| # | Etap | Zakres | Gotowe, gdy |
| --- | --- | --- | --- |
| 1 | Prototyp bez zapisu danych | Projekt Xcode (iOS 27, SwiftUI), trzy ekrany: startowy, lista list, detale listy; nawigacja; logika startu (0 / 1 / kilka list, lista domyślna); tworzenie i usuwanie list, pod-list i pozycji, odhaczanie; wszystko tylko w pamięci; zaślepka sprawdzenia konta iCloud na ekranie startowym (minimum 1 s); String Catalog PL/EN; testy logiki (Swift Testing); krótki README.md (opis, wymagania: Xcode z SDK iOS 27, uruchomienie, odnośnik do PLAN.md) | Aplikacja uruchamia się na iPhonie/symulatorze, da się przejść przez wszystkie ekrany; po zamknięciu dane znikają |
| 2 | Zapis lokalny | Model Core Data, listy, pod-listy, pozycje, lista domyślna; zapis między uruchomieniami | Dane przetrwają zamknięcie aplikacji; testy zapisu przechodzą |
| 3 | Synchronizacja iCloud | Baza prywatna CloudKit; ekran startowy sprawdza status konta iCloud (`CKContainer.accountStatus`), przy braku konta informuje i pozwala kontynuować bez synchronizacji; ekran startowy pokazuje się co najmniej 1 s i czeka na zakończenie synchronizacji | Zmiany widać na dwóch urządzeniach tego samego konta |
| – | Projekt UI w Figma | Krzysztof projektuje wygląd na bazie działającego prototypu; ustalamy sposób dodawania, usuwania i odhaczania pozycji | Zatwierdzone projekty ekranów |
| 4 | Pozycje wg projektu | Dodawanie, odhaczanie (wyszarzenie), usuwanie, zmiana kolejności zgodnie z Figma; zmiana nazwy list i pod-list | Pełna obsługa pozycji offline |
| 5 | Wygląd wg Figma | Dopasowanie trzech ekranów do projektu; ikona i kolor listy; testy UI | Ekrany zgodne z projektem |
| 6 | Udostępnianie | CKShare listy głównej z pod-listami, zaproszenia, uprawnienia odczyt / odhaczanie / pełna edycja (egzekwowane w aplikacji); ostrzeżenie przy usuwaniu listy udostępnionej; powiadomienia o zmianach na listach udostępnionych (subskrypcje CloudKit i powiadomienia push, bez własnego serwera) | Druga osoba dołącza i ma właściwe uprawnienia |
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
- Wchodzi: nawigacja z ekranu list do detali (`NavigationLink` + `navigationDestination`, powrót standardowym przyciskiem i gestem); ekran detali z tytułem (nazwa listy) i pozycjami listy głównej; grafika w miejscu pustej listy pozycji; przewijany poziomo pasek pod-list na dole ekranu z okrągłym przyciskiem „+” na końcu; dane listy przekazywane z ekranu list.
- Nie wchodzi: wczytywanie listy z `ListsDataService`; zastępowanie pozycji pozycjami wybranej pod-listy i tworzenie pod-listy (krok 3, przyciski tylko logują); dodawanie, odhaczanie i usuwanie pozycji; automatyczne otwieranie detali po starcie (1 lista / lista domyślna).

**Pliki do utworzenia / zmiany**
- `Screens/ListDetail/ListDetailView.swift` – ekran detali: pozycje albo `EmptyListPlaceholder`, pasek pod-list.
- `Screens/ListDetail/ListDetailViewModel.swift` – przekazana lista, wyświetlane pozycje i pod-listy, akcje przycisków (na razie log `UI: …` i `TODO(step-3)`).
- `Core/UIComponents/EmptyListPlaceholder.swift` – grafika pustej listy (roboczo ikona SF Symbols).
- `Core/UIComponents/CircleAddButton.swift` – okrągły przycisk „+”, wspólny dla ekranu list i detali.
- `Screens/Lists/ListsView.swift` – wiersz listy jako `NavigationLink`, `navigationDestination` do detali, przycisk dodawania przez `CircleAddButton`.
- `Screens/Lists/ListsViewModel.swift` – `makeListDetailViewModel(for:)` zamiast `selectList(_:)`.
- `Localizable.xcstrings` – `emptyListPlaceholder.label`, `listDetail.addSublist` (EN, PL).

**Oczekiwane zachowanie**
- Dotknięcie listy otwiera jej detale z nazwą w tytule i pozycjami listy głównej; odhaczone pozycje są wyszarzone.
- Lista bez pozycji pokazuje grafikę zamiast listy pozycji.
- Na dole ekranu przyciski pod-list i „+”; ich dotknięcie tylko zapisuje wpis w loggerze.
- Przycisk „wstecz” i gest krawędzi wracają do ekranu list.

**Testy**
- W fazie logiki: `ListDetailViewModel` pokazuje pozycje i pod-listy przekazanej listy; `ListsViewModel.makeListDetailViewModel(for:)` przekazuje wybraną listę.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Z ekranu list da się przejść do detali każdej listy i wrócić

### Krok 3: Wybór pod-listy w detalach listy

**Cel:** dotknięcie nazwy pod-listy na pasku na dole ekranu detali pokazuje pozycje tej pod-listy zamiast pozycji listy głównej.

**Faza:** UI i logika (wybór pod-listy to tylko stan ekranu w ViewModelu, bez serwisów)

**Zakres**
- Wchodzi: wybór pod-listy dotknięciem jej przycisku na pasku; wyróżnienie wybranej pod-listy kolorem (szkło w kolorze akcentu); najwyżej jedna wybrana pod-lista; pozycje wybranej pod-listy w miejscu pozycji listy głównej; `EmptyListPlaceholder` dla pustej pod-listy; odznaczenie ponownym dotknięciem i powrót do pozycji listy głównej; testy logiki.
- Nie wchodzi: tworzenie nowej pod-listy przyciskiem „+” (nadal tylko log); dodawanie, odhaczanie i usuwanie pozycji; zapamiętywanie wybranej pod-listy po wyjściu z ekranu.

**Pliki do utworzenia / zmiany**
- `Screens/ListDetail/ListDetailViewModel.swift` – `selectedSublistID`, `isSelected(_:)`, `sublistTapped(_:)` przełącza wybór; `items` zwraca pozycje wybranej pod-listy albo listy głównej.
- `Screens/ListDetail/ListDetailView.swift` – przycisk wybranej pod-listy ze stylem `.glass(.regular.tint(.accentColor))`.
- `MyListTests/ListDetailViewModelTests.swift` – testy wyboru pod-listy.

**Oczekiwane zachowanie**
- Po otwarciu detali żadna pod-lista nie jest wybrana, widać pozycje listy głównej.
- Dotknięcie pod-listy wyróżnia jej przycisk i pokazuje jej pozycje (albo grafikę pustej listy).
- Dotknięcie innej pod-listy przenosi wyróżnienie i pokazuje jej pozycje.
- Ponowne dotknięcie wybranej pod-listy usuwa wyróżnienie i przywraca pozycje listy głównej.

**Testy**
- `ListDetailViewModel`: bez wyboru pokazuje pozycje listy głównej; wybór pod-listy pokazuje jej pozycje; wybór innej pod-listy zmienia wybór; ponowne dotknięcie odznacza; pusta pod-lista daje pustą listę pozycji.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Wybór, zmiana i odznaczenie pod-listy działają zgodnie z opisem

### Krok 4: Tworzenie pod-listy

**Cel:** przycisk „+” na pasku pod-list w detalach listy tworzy nową pod-listę, w ten sam sposób jak dodawanie listy na ekranie list.

**Faza:** UI i logika (wzorem dodawania listy, które ma już obie fazy)

**Zakres**
- Wchodzi: alert z polem na nazwę po dotknięciu „+”; utworzenie pod-listy w `ListsDataService` i dopisanie jej na koniec paska; pominięcie pustej nazwy; nazwa bez spacji na brzegach; przy błędzie serwisu pod-listy się nie zmieniają, a szczegóły trafiają do loggera; testy logiki.
- Nie wchodzi: zmiana nazwy i usuwanie pod-listy; automatyczny wybór nowej pod-listy; alert z informacją o błędzie dla użytkownika.

**Pliki do utworzenia / zmiany**
- `Core/Services/ListsDataService.swift` – `createSublist(name:listID:)`; dla nieistniejącej listy błąd `listNotFound`.
- `Screens/ListDetail/ListDetailViewModel.swift` – serwis list wstrzykiwany przez `init`; `isNewSublistAlertPresented`, `newSublistName`, `addSublistTapped()`, `createSublist()`.
- `Screens/ListDetail/ListDetailView.swift` – alert nowej pod-listy (pole nazwy, „Anuluj”, „Dodaj”).
- `Screens/Lists/ListsViewModel.swift` – `makeListDetailViewModel(for:)` przekazuje serwis list.
- `Localizable.xcstrings` – `newSublistAlert.title`, `newSublistAlert.namePlaceholder`, `newSublistAlert.add` (EN, PL).
- `MyListTests/ListDetailViewModelTests.swift`, `MyListTests/ListsDataServiceImpTests.swift`, `MyListTests/ListsViewModelTests.swift` – testy i zaślepki serwisu.

**Oczekiwane zachowanie**
- Dotknięcie „+” pokazuje alert „Nowa pod-lista” z pustym polem nazwy.
- „Dodaj” z niepustą nazwą dopisuje pod-listę na koniec paska; „Anuluj” zamyka alert bez zmian.
- Po powrocie do ekranu list i ponownym otwarciu tej samej listy nowa pod-lista nadal jest widoczna (do zamknięcia aplikacji).

**Testy**
- `ListsDataServiceImp`: pod-lista dopisana na koniec pod-list wskazanej listy, inne listy bez zmian; nieistniejąca lista rzuca `listNotFound`.
- `ListDetailViewModel`: „+” pokazuje pusty alert; utworzenie dopisuje pod-listę z przyciętą nazwą w ViewModelu i serwisie; pusta nazwa nic nie robi; błąd serwisu zostawia pod-listy bez zmian.

**Kryteria „gotowe”**
- [ ] Projekt się buduje bez ostrzeżeń
- [ ] Testy przechodzą
- [ ] Nowa pod-lista pojawia się na pasku i zostaje po powrocie do listy

## Architektura i technologie

Decyzja: SwiftUI + Core Data z NSPersistentCloudKitContainer, z bazą prywatną i współdzieloną CloudKit. Bez własnego serwera; miejsce na dane każdy opłaca w swoim iCloud.

- **UI:** SwiftUI, iOS 27.0+.
- **Dane lokalne:** Core Data, działa offline.
- **Synchronizacja:** NSPersistentCloudKitContainer – baza prywatna (własne listy) i współdzielona (listy innych osób).
- **Współdzielenie:** CKShare na poziomie listy głównej (pod-listy i pozycje wchodzą do tego samego udziału); zaproszenie wysyłane linkiem.
- **Uprawnienia:** CKShare daje tylko odczyt lub odczyt-zapis. Poziom „odhaczanie” to udział odczyt-zapis z ograniczeniem w aplikacji (zapisywana rola uczestnika, interfejs pozwala tylko odhaczać). Ograniczenie nie jest egzekwowane po stronie serwera.
- **Teksty:** String Catalog (Localizable.xcstrings), PL i EN.
- **Kod:** Git, prywatne repozytorium GitHub.

## Model danych

Model w kodzie (`Core/Models/`) to struktury wartościowe `ShoppingList` i `ShoppingItem` (`Identifiable`, `Hashable`, `Sendable`). Lista i pod-lista to ten sam typ; pod-listy są zagnieżdżone w `sublists` listy głównej. Tylko jeden poziom: pod-lista nie ma własnych pod-list (pilnuje aplikacja). Udostępniana jest lista główna.

| Typ | Pole | Typ Swift | Uwagi |
| --- | --- | --- | --- |
| ShoppingList | id | UUID | stałe (`let`) |
| ShoppingList | name | String |  |
| ShoppingList | createdAt | Date | stałe; listy wyświetlane według niej rosnąco |
| ShoppingList | sortOrder | Double | domyślnie 0; kolejność ręczna na przyszłość, na razie nieużywana |
| ShoppingList | items | [ShoppingItem] | pozycje listy |
| ShoppingList | sublists | [ShoppingList] | pod-listy; tylko jeden poziom |
| ShoppingItem | id | UUID | stałe (`let`) |
| ShoppingItem | name | String | w v1 jedyne pole treści |
| ShoppingItem | sortOrder | Double | domyślnie 0; Double ułatwia wstawianie między elementy |
| ShoppingItem | createdAt | Date | stałe; kiedy dodano |
| ShoppingItem | updatedAt | Date |  |
| ShoppingItem | createdBy | String? | kto dodał (identyfikator użytkownika iCloud) |
| ShoppingItem | isChecked | Bool | domyślnie false |
| ShoppingItem | checkedAt | Date? | kiedy odhaczono; `nil`, gdy nieodhaczona |
| ShoppingItem | checkedBy | String? | kto odhaczył (identyfikator użytkownika iCloud) |

Przy przejściu na Core Data z CloudKit zagnieżdżenie zostanie odwzorowane relacjami (lista ↔ pod-listy, lista ↔ pozycje, z odwrotnościami i usuwaniem kaskadowym). Wymogi CloudKit: wszystkie atrybuty opcjonalne lub z wartością domyślną, relacje opcjonalne i z odwrotnością, bez ograniczeń unikalności.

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
- [x] **Kolejność list i pod-list?** Kolejność utworzenia, bez sortowania.
- [x] **Usuwanie listy głównej?** Po potwierdzeniu usuwa wszystko (pod-listy i pozycje); przy udostępnionej ostrzeżenie.
- [x] **Ikona i kolor listy?** W v1 tylko nazwa; ikona i kolor razem z projektem w Figma.
- [x] **Kto dodał / odhaczył?** Zapisywane w modelu od początku, wyświetlanie później.
- [x] **Powiadomienia?** W v1 brak; w etapie współdzielenia powiadomienia o zmianach.
- [x] **Testy?** Swift Testing od etapu 1, testy UI po projekcie w Figma.
- [x] **Tryb ciemny i dostępność?** Po projekcie w Figma.
- [ ] Ekran startowy: co zrobić, gdy synchronizacja się przedłuża albo nie ma internetu (maksymalny czas oczekiwania)?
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
