/// The cities of the travel passport: name, flag, a landmark for the guessing
/// game and the place on the world map (degrees). The order is the order in
/// which the stamps are earned; the first 30 are the cities of the first
/// version and must stay where they are (stamps keep the city name).
class Stadt {
  final String name;
  final String flagge;

  /// Land for the flag question ("Frankreich").
  final String land;

  /// Something to see there, short enough for a button.
  final String wahrzeichen;
  final double breite;
  final double laenge;
  const Stadt(this.name, this.flagge, this.land, this.wahrzeichen, this.breite,
      this.laenge);

  /// Part of the world, for the colour of the puzzle picture.
  Erdteil get erdteil {
    if (laenge < -30) return Erdteil.amerika;
    if (laenge > 110 && breite < -10) return Erdteil.ozeanien;
    if (laenge > 150) return Erdteil.ozeanien;
    // Near East and Caucasus belong to Asia, Moscow and the North to Europe
    if (laenge > 34.5 && breite > 12 && breite < 46) return Erdteil.asien;
    // Iceland (−22°) is Europe; Tunis and Algiers (37° N and south) are Africa
    if (laenge >= -25 && laenge <= 60) {
      return breite > 37 ? Erdteil.europa : Erdteil.afrika;
    }
    return Erdteil.asien;
  }
}

enum Erdteil { europa, afrika, asien, amerika, ozeanien }

const List<Stadt> staedte = [
  // English-speaking places first, then around the world
  Stadt('London', '🇬🇧', 'Großbritannien', 'Big Ben', 51.5, -0.1),
  Stadt('Dublin', '🇮🇪', 'Irland', 'Trinity College', 53.3, -6.3),
  // Scotland: black flag + tag letters "gbsct" + end tag
  Stadt('Edinburgh', '\u{1F3F4}\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}', 'Schottland', 'Edinburgh Castle', 55.95, -3.2),
  Stadt('New York', '🇺🇸', 'USA', 'Freiheitsstatue', 40.7, -74.0),
  Stadt('Toronto', '🇨🇦', 'Kanada', 'CN Tower', 43.65, -79.4),
  Stadt('Sydney', '🇦🇺', 'Australien', 'Opernhaus', -33.9, 151.2),
  Stadt('Kapstadt', '🇿🇦', 'Südafrika', 'Tafelberg', -33.9, 18.4),
  Stadt('Paris', '🇫🇷', 'Frankreich', 'Eiffelturm', 48.9, 2.35),
  Stadt('Rom', '🇮🇹', 'Italien', 'Kolosseum', 41.9, 12.5),
  Stadt('Madrid', '🇪🇸', 'Spanien', 'Königspalast', 40.4, -3.7),
  Stadt('Lissabon', '🇵🇹', 'Portugal', 'Torre de Belém', 38.7, -9.1),
  Stadt('Reykjavík', '🇮🇸', 'Island', 'Hallgrímskirkja', 64.1, -21.9),
  Stadt('Oslo', '🇳🇴', 'Norwegen', 'Vigeland-Park', 59.9, 10.75),
  Stadt('Kopenhagen', '🇩🇰', 'Dänemark', 'Kleine Meerjungfrau', 55.7, 12.6),
  Stadt('Wien', '🇦🇹', 'Österreich', 'Schloss Schönbrunn', 48.2, 16.4),
  Stadt('Athen', '🇬🇷', 'Griechenland', 'Akropolis', 38.0, 23.7),
  Stadt('Istanbul', '🇹🇷', 'Türkei', 'Hagia Sophia', 41.0, 29.0),
  Stadt('Kairo', '🇪🇬', 'Ägypten', 'Pyramiden von Gizeh', 30.0, 31.2),
  Stadt('Nairobi', '🇰🇪', 'Kenia', 'Giraffe Centre', -1.3, 36.8),
  Stadt('Dubai', '🇦🇪', 'Vereinigte Arabische Emirate', 'Burj Khalifa', 25.2, 55.3),
  Stadt('Delhi', '🇮🇳', 'Indien', 'India Gate', 28.6, 77.2),
  Stadt('Bangkok', '🇹🇭', 'Thailand', 'Wat Arun', 13.75, 100.5),
  Stadt('Singapur', '🇸🇬', 'Singapur', 'Marina Bay Sands', 1.35, 103.8),
  Stadt('Tokio', '🇯🇵', 'Japan', 'Tokyo Skytree', 35.7, 139.7),
  Stadt('Seoul', '🇰🇷', 'Südkorea', 'Gyeongbokgung-Palast', 37.6, 127.0),
  Stadt('San Francisco', '🇺🇸', 'USA', 'Golden Gate Bridge', 37.8, -122.4),
  Stadt('Mexiko-Stadt', '🇲🇽', 'Mexiko', 'Zócalo', 19.4, -99.1),
  Stadt('Rio de Janeiro', '🇧🇷', 'Brasilien', 'Christusstatue', -22.9, -43.2),
  Stadt('Buenos Aires', '🇦🇷', 'Argentinien', 'Obelisk', -34.6, -58.4),
  Stadt('Auckland', '🇳🇿', 'Neuseeland', 'Sky Tower', -36.85, 174.8),
  // Germany and its neighbourhood, close to home
  Stadt('München', '🇩🇪', 'Deutschland', 'Marienplatz mit Rathaus', 48.14, 11.58),
  Stadt('Hamburg', '🇩🇪', 'Deutschland', 'Elbphilharmonie', 53.55, 9.99),
  Stadt('Köln', '🇩🇪', 'Deutschland', 'Kölner Dom', 50.94, 6.96),
  Stadt('Dresden', '🇩🇪', 'Deutschland', 'Frauenkirche', 51.05, 13.74),
  Stadt('Frankfurt am Main', '🇩🇪', 'Deutschland', 'Römer', 50.11, 8.68),
  Stadt('Stuttgart', '🇩🇪', 'Deutschland', 'Fernsehturm', 48.78, 9.18),
  Stadt('Nürnberg', '🇩🇪', 'Deutschland', 'Kaiserburg', 49.45, 11.08),
  Stadt('Heidelberg', '🇩🇪', 'Deutschland', 'Heidelberger Schloss', 49.41, 8.69),
  Stadt('Lübeck', '🇩🇪', 'Deutschland', 'Holstentor', 53.87, 10.69),
  Stadt('Leipzig', '🇩🇪', 'Deutschland', 'Völkerschlachtdenkmal', 51.34, 12.37),
  Stadt('Bremen', '🇩🇪', 'Deutschland', 'Bremer Stadtmusikanten', 53.08, 8.8),
  Stadt('Regensburg', '🇩🇪', 'Deutschland', 'Steinerne Brücke', 49.02, 12.1),
  Stadt('Salzburg', '🇦🇹', 'Österreich', 'Festung Hohensalzburg', 47.8, 13.04),
  Stadt('Innsbruck', '🇦🇹', 'Österreich', 'Goldenes Dachl', 47.27, 11.39),
  Stadt('Zürich', '🇨🇭', 'Schweiz', 'Grossmünster', 47.37, 8.54),
  Stadt('Luzern', '🇨🇭', 'Schweiz', 'Kapellbrücke', 47.05, 8.31),
  Stadt('Straßburg', '🇫🇷', 'Frankreich', 'Straßburger Münster', 48.58, 7.75),
  Stadt('Mailand', '🇮🇹', 'Italien', 'Mailänder Dom', 45.46, 9.19),
  Stadt('Krakau', '🇵🇱', 'Polen', 'Wawel', 50.06, 19.94),
  Stadt('Brügge', '🇧🇪', 'Belgien', 'Belfried', 51.21, 3.22),
  // Europe
  Stadt('Berlin', '🇩🇪', 'Deutschland', 'Brandenburger Tor', 52.5, 13.4),
  Stadt('Amsterdam', '🇳🇱', 'Niederlande', 'Anne-Frank-Haus', 52.4, 4.9),
  Stadt('Brüssel', '🇧🇪', 'Belgien', 'Atomium', 50.85, 4.35),
  Stadt('Prag', '🇨🇿', 'Tschechien', 'Karlsbrücke', 50.1, 14.4),
  Stadt('Budapest', '🇭🇺', 'Ungarn', 'Parlamentsgebäude', 47.5, 19.05),
  Stadt('Warschau', '🇵🇱', 'Polen', 'Kulturpalast', 52.2, 21.0),
  Stadt('Stockholm', '🇸🇪', 'Schweden', 'Vasa-Museum', 59.3, 18.1),
  Stadt('Helsinki', '🇫🇮', 'Finnland', 'Dom von Helsinki', 60.2, 24.9),
  Stadt('Bukarest', '🇷🇴', 'Rumänien', 'Parlamentspalast', 44.4, 26.1),
  Stadt('Bern', '🇨🇭', 'Schweiz', 'Zytglogge', 46.95, 7.45),
  Stadt('Barcelona', '🇪🇸', 'Spanien', 'Sagrada Família', 41.4, 2.17),
  Stadt('Venedig', '🇮🇹', 'Italien', 'Markusplatz', 45.44, 12.3),
  Stadt('Dubrovnik', '🇭🇷', 'Kroatien', 'Stadtmauer', 42.65, 18.1),
  Stadt('Sofia', '🇧🇬', 'Bulgarien', 'Alexander-Newski-Kathedrale', 42.7, 23.3),
  Stadt('Belgrad', '🇷🇸', 'Serbien', 'Festung Kalemegdan', 44.8, 20.5),
  Stadt('Tallinn', '🇪🇪', 'Estland', 'Altstadt mit Rathausplatz', 59.4, 24.75),
  Stadt('Riga', '🇱🇻', 'Lettland', 'Schwarzhäupterhaus', 56.95, 24.1),
  Stadt('Vilnius', '🇱🇹', 'Litauen', 'Gediminas-Turm', 54.7, 25.3),
  Stadt('Luxemburg', '🇱🇺', 'Luxemburg', 'Bock-Kasematten', 49.6, 6.1),
  Stadt('Ljubljana', '🇸🇮', 'Slowenien', 'Drachenbrücke', 46.05, 14.5),
  Stadt('Bratislava', '🇸🇰', 'Slowakei', 'Burg Bratislava', 48.15, 17.1),
  // Africa
  Stadt('Marrakesch', '🇲🇦', 'Marokko', 'Djemaa el Fna', 31.6, -8.0),
  Stadt('Tunis', '🇹🇳', 'Tunesien', 'Medina von Tunis', 36.8, 10.2),
  Stadt('Algier', '🇩🇿', 'Algerien', 'Kasbah', 36.75, 3.05),
  Stadt('Accra', '🇬🇭', 'Ghana', 'Black Star Square', 5.6, -0.2),
  Stadt('Dakar', '🇸🇳', 'Senegal', 'Denkmal der afrikanischen Renaissance', 14.7, -17.45),
  Stadt('Addis Abeba', '🇪🇹', 'Äthiopien', 'Nationalmuseum mit „Lucy“', 9.0, 38.75),
  Stadt('Windhoek', '🇳🇦', 'Namibia', 'Christuskirche', -22.55, 17.1),
  Stadt('Antananarivo', '🇲🇬', 'Madagaskar', 'Königinnenpalast Rova', -18.9, 47.5),
  // Asia
  Stadt('Amman', '🇯🇴', 'Jordanien', 'Römisches Theater', 31.95, 35.9),
  Stadt('Riad', '🇸🇦', 'Saudi-Arabien', 'Kingdom Centre', 24.7, 46.7),
  Stadt('Teheran', '🇮🇷', 'Iran', 'Azadi-Turm', 35.7, 51.4),
  Stadt('Doha', '🇶🇦', 'Katar', 'Museum für Islamische Kunst', 25.3, 51.5),
  Stadt('Maskat', '🇴🇲', 'Oman', 'Sultan-Qabus-Moschee', 23.6, 58.6),
  Stadt('Kathmandu', '🇳🇵', 'Nepal', 'Swayambhunath', 27.7, 85.3),
  Stadt('Colombo', '🇱🇰', 'Sri Lanka', 'Gangaramaya-Tempel', 6.9, 79.85),
  Stadt('Dhaka', '🇧🇩', 'Bangladesch', 'Lalbagh-Fort', 23.8, 90.4),
  Stadt('Peking', '🇨🇳', 'China', 'Verbotene Stadt', 39.9, 116.4),
  Stadt('Hanoi', '🇻🇳', 'Vietnam', 'Ho-Chi-Minh-Mausoleum', 21.0, 105.85),
  Stadt('Phnom Penh', '🇰🇭', 'Kambodscha', 'Königspalast', 11.55, 104.9),
  Stadt('Yangon', '🇲🇲', 'Myanmar', 'Shwedagon-Pagode', 16.8, 96.15),
  Stadt('Manila', '🇵🇭', 'Philippinen', 'Intramuros', 14.6, 121.0),
  Stadt('Jakarta', '🇮🇩', 'Indonesien', 'Nationaldenkmal Monas', -6.2, 106.8),
  Stadt('Kuala Lumpur', '🇲🇾', 'Malaysia', 'Petronas Towers', 3.15, 101.7),
  Stadt('Ulaanbaatar', '🇲🇳', 'Mongolei', 'Sükhbaatar-Platz', 47.9, 106.9),
  Stadt('Astana', '🇰🇿', 'Kasachstan', 'Bajterek-Turm', 51.15, 71.4),
  Stadt('Tiflis', '🇬🇪', 'Georgien', 'Narikala-Festung', 41.7, 44.8),
  Stadt('Baku', '🇦🇿', 'Aserbaidschan', 'Flame Towers', 40.4, 49.9),
  Stadt('Jerewan', '🇦🇲', 'Armenien', 'Kaskade', 40.2, 44.5),
  // Americas
  Stadt('Havanna', '🇨🇺', 'Kuba', 'Malecón', 23.1, -82.4),
  Stadt('Panama-Stadt', '🇵🇦', 'Panama', 'Panamakanal', 9.0, -79.5),
  Stadt('San José', '🇨🇷', 'Costa Rica', 'Nationaltheater', 9.9, -84.1),
  Stadt('Bogotá', '🇨🇴', 'Kolumbien', 'Monserrate', 4.7, -74.1),
  Stadt('Quito', '🇪🇨', 'Ecuador', 'Mitad del Mundo', -0.2, -78.5),
  Stadt('Lima', '🇵🇪', 'Peru', 'Plaza Mayor', -12.05, -77.04),
  Stadt('La Paz', '🇧🇴', 'Bolivien', 'Seilbahn Mi Teleférico', -16.5, -68.15),
  Stadt('Santiago de Chile', '🇨🇱', 'Chile', 'Cerro San Cristóbal', -33.45, -70.65),
  Stadt('Montevideo', '🇺🇾', 'Uruguay', 'Rambla', -34.9, -56.2),
  Stadt('Asunción', '🇵🇾', 'Paraguay', 'Palacio de López', -25.3, -57.6),
  Stadt('Caracas', '🇻🇪', 'Venezuela', 'Pantheon', 10.5, -66.9),
  // Oceania
];
