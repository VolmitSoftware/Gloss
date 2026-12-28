/// The words that stand for one thing of the game in every language.
part of '../localization_catalog.dart';

const Map<String, Map<String, String>> _pitchGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'field.pitch.sound': 'Tonhöhe',
        'field.pitch.orientation': 'Neigung',
      },
      'es_ES': <String, String>{
        'field.pitch.sound': 'Tono',
        'field.pitch.orientation': 'Inclinación',
      },
      'fi_FI': <String, String>{
        'field.pitch.sound': 'Sävelkorkeus',
        'field.pitch.orientation': 'Kallistus',
      },
      'fr_FR': <String, String>{
        'field.pitch.sound': 'Hauteur',
        'field.pitch.orientation': 'Inclinaison',
      },
      'he_IL': <String, String>{
        'field.pitch.sound': 'גובה צליל',
        'field.pitch.orientation': 'הטיה',
      },
      'it_IT': <String, String>{
        'field.pitch.sound': 'Tonalità',
        'field.pitch.orientation': 'Inclinazione',
      },
      'ja-JP': <String, String>{
        'field.pitch.sound': '音の高さ',
        'field.pitch.orientation': '傾き',
      },
      'ko_KR': <String, String>{
        'field.pitch.sound': '음높이',
        'field.pitch.orientation': '기울기',
      },
      'lt_LT': <String, String>{
        'field.pitch.sound': 'Garso aukštis',
        'field.pitch.orientation': 'Posvyris',
      },
      'nl_NL': <String, String>{
        'field.pitch.sound': 'Toonhoogte',
        'field.pitch.orientation': 'Kanteling',
      },
      'pl_PL': <String, String>{
        'field.pitch.sound': 'Wysokość dźwięku',
        'field.pitch.orientation': 'Nachylenie',
      },
      'pt_PT': <String, String>{
        'field.pitch.sound': 'Tom',
        'field.pitch.orientation': 'Inclinação',
      },
      'ru_RU': <String, String>{
        'field.pitch.sound': 'Высота звука',
        'field.pitch.orientation': 'Наклон',
      },
      'tr_TR': <String, String>{
        'field.pitch.sound': 'Ses perdesi',
        'field.pitch.orientation': 'Eğim',
      },
      'vi_VI': <String, String>{
        'field.pitch.sound': 'Cao độ',
        'field.pitch.orientation': 'Độ nghiêng',
      },
      'zh_CN': <String, String>{
        'field.pitch.sound': '音高',
        'field.pitch.orientation': '俯仰角',
      },
      'zh_TW': <String, String>{
        'field.pitch.sound': '音高',
        'field.pitch.orientation': '俯仰角',
      },
    };

const Map<String, Map<String, String>> _historyBooleanGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'history.boolean.true': 'wahr',
        'history.boolean.false': 'falsch',
      },
      'es_ES': <String, String>{
        'history.boolean.true': 'verdadero',
        'history.boolean.false': 'falso',
      },
      'fi_FI': <String, String>{
        'history.boolean.true': 'tosi',
        'history.boolean.false': 'epätosi',
      },
      'fr_FR': <String, String>{
        'history.boolean.true': 'vrai',
        'history.boolean.false': 'faux',
      },
      'he_IL': <String, String>{
        'history.boolean.true': 'אמת',
        'history.boolean.false': 'שקר',
      },
      'it_IT': <String, String>{
        'history.boolean.true': 'vero',
        'history.boolean.false': 'falso',
      },
      'ja-JP': <String, String>{
        'history.boolean.true': '真',
        'history.boolean.false': '偽',
      },
      'ko_KR': <String, String>{
        'history.boolean.true': '참',
        'history.boolean.false': '거짓',
      },
      'lt_LT': <String, String>{
        'history.boolean.true': 'tiesa',
        'history.boolean.false': 'netiesa',
      },
      'nl_NL': <String, String>{
        'history.boolean.true': 'waar',
        'history.boolean.false': 'onwaar',
      },
      'pl_PL': <String, String>{
        'history.boolean.true': 'prawda',
        'history.boolean.false': 'fałsz',
      },
      'pt_PT': <String, String>{
        'history.boolean.true': 'verdadeiro',
        'history.boolean.false': 'falso',
      },
      'ru_RU': <String, String>{
        'history.boolean.true': 'истина',
        'history.boolean.false': 'ложь',
      },
      'tr_TR': <String, String>{
        'history.boolean.true': 'doğru',
        'history.boolean.false': 'yanlış',
      },
      'vi_VI': <String, String>{
        'history.boolean.true': 'đúng',
        'history.boolean.false': 'sai',
      },
      'zh_CN': <String, String>{
        'history.boolean.true': '真',
        'history.boolean.false': '假',
      },
      'zh_TW': <String, String>{
        'history.boolean.true': '真',
        'history.boolean.false': '假',
      },
    };

const Map<String, Map<String, String>> _soundCategoryGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'sound_category.master': 'Gesamtlautstärke',
        'sound_category.music': 'Musik',
        'sound_category.record': 'Musikblöcke',
        'sound_category.weather': 'Wetter',
        'sound_category.block': 'Blöcke',
        'sound_category.hostile': 'Feindliche Kreaturen',
        'sound_category.neutral': 'Freundliche Kreaturen',
        'sound_category.player': 'Spieler',
        'sound_category.ambient': 'Atmosphäre/Umgebung',
        'sound_category.voice': 'Sprachausgabe/Stimme',
      },
      'es_ES': <String, String>{
        'sound_category.master': 'Volumen general',
        'sound_category.music': 'Música',
        'sound_category.record': 'Bloques musicales',
        'sound_category.weather': 'Clima',
        'sound_category.block': 'Bloques',
        'sound_category.hostile': 'Criaturas hostiles',
        'sound_category.neutral': 'Criaturas pacíficas',
        'sound_category.player': 'Jugadores',
        'sound_category.ambient': 'Ambiente/Entorno',
        'sound_category.voice': 'Narrador/Voz',
      },
      'fi_FI': <String, String>{
        'sound_category.master': 'Kaikki äänet',
        'sound_category.music': 'Musiikki',
        'sound_category.record': 'Levysoitin/Sointukuutiot',
        'sound_category.weather': 'Sää',
        'sound_category.block': 'Kuutiot',
        'sound_category.hostile': 'Vihamieliset olennot',
        'sound_category.neutral': 'Ystävälliset olennot',
        'sound_category.player': 'Pelaajat',
        'sound_category.ambient': 'Tunnelma/Ympäristö',
        'sound_category.voice': 'Lukija/Ääni',
      },
      'fr_FR': <String, String>{
        'sound_category.master': 'Volume principal',
        'sound_category.music': 'Musique',
        'sound_category.record': 'Blocs musicaux',
        'sound_category.weather': 'Météo',
        'sound_category.block': 'Blocs',
        'sound_category.hostile': 'Créatures hostiles',
        'sound_category.neutral': 'Créatures passives',
        'sound_category.player': 'Joueurs',
        'sound_category.ambient': 'Environnement',
        'sound_category.voice': 'Narrateur',
      },
      'he_IL': <String, String>{
        'sound_category.master': 'עוצמה ראשית',
        'sound_category.music': 'מוזיקה',
        'sound_category.record': 'תיבת נגינה/תיבת צליל',
        'sound_category.weather': 'מזג אוויר',
        'sound_category.block': 'בלוקים',
        'sound_category.hostile': 'יצורים עוינים',
        'sound_category.neutral': 'יצורים ידידותיים',
        'sound_category.player': 'שחקנים',
        'sound_category.ambient': 'אווירה/סביבה',
        'sound_category.voice': 'קריינות/דיבור',
      },
      'it_IT': <String, String>{
        'sound_category.master': 'Volume generale',
        'sound_category.music': 'Musica',
        'sound_category.record': 'Blocchi musicali',
        'sound_category.weather': 'Tempo atmosferico',
        'sound_category.block': 'Blocchi',
        'sound_category.hostile': 'Creature ostili',
        'sound_category.neutral': 'Creature pacifiche',
        'sound_category.player': 'Giocatori',
        'sound_category.ambient': 'Ambiente',
        'sound_category.voice': 'Assistente vocale',
      },
      'ja-JP': <String, String>{
        'sound_category.master': '主音量',
        'sound_category.music': 'BGM',
        'sound_category.record': 'ジュークボックス／音符ブロック',
        'sound_category.weather': '天候',
        'sound_category.block': 'ブロック',
        'sound_category.hostile': '敵対的Mob',
        'sound_category.neutral': '友好的Mob',
        'sound_category.player': 'プレイヤー',
        'sound_category.ambient': '環境音',
        'sound_category.voice': '音声読み上げ／声',
      },
      'ko_KR': <String, String>{
        'sound_category.master': '전체 음량',
        'sound_category.music': '음악',
        'sound_category.record': '주크박스/소리 블록',
        'sound_category.weather': '날씨',
        'sound_category.block': '블록',
        'sound_category.hostile': '적대적 몹',
        'sound_category.neutral': '친화적 몹',
        'sound_category.player': '플레이어',
        'sound_category.ambient': '분위기/환경',
        'sound_category.voice': '내레이터/음성',
      },
      'lt_LT': <String, String>{
        'sound_category.master': 'Garso stiprumas',
        'sound_category.music': 'Muzika',
        'sound_category.record': 'Grotuvai/natų blokai',
        'sound_category.weather': 'Oras',
        'sound_category.block': 'Blokai',
        'sound_category.hostile': 'Priešiški padarai',
        'sound_category.neutral': 'Draugiški padarai',
        'sound_category.player': 'Žaidėjai',
        'sound_category.ambient': 'Fonas/aplinka',
        'sound_category.voice': 'Įgarsintojas/balsas',
      },
      'nl_NL': <String, String>{
        'sound_category.master': 'Hoofdvolume',
        'sound_category.music': 'Muziek',
        'sound_category.record': 'Platenspeler/nootblokken',
        'sound_category.weather': 'Weer',
        'sound_category.block': 'Blokken',
        'sound_category.hostile': 'Vijandige wezens',
        'sound_category.neutral': 'Vriendelijke wezens',
        'sound_category.player': 'Spelers',
        'sound_category.ambient': 'Omgeving',
        'sound_category.voice': 'Verteller/stem',
      },
      'pl_PL': <String, String>{
        'sound_category.master': 'Ogólny poziom głośności',
        'sound_category.music': 'Muzyka',
        'sound_category.record': 'Bloki dźwiękowe',
        'sound_category.weather': 'Pogoda',
        'sound_category.block': 'Bloki',
        'sound_category.hostile': 'Wrogie stworzenia',
        'sound_category.neutral': 'Przyjazne stworzenia',
        'sound_category.player': 'Gracze',
        'sound_category.ambient': 'Otoczenie/środowisko',
        'sound_category.voice': 'Narrator/Głos',
      },
      'pt_PT': <String, String>{
        'sound_category.master': 'Volume geral',
        'sound_category.music': 'Música',
        'sound_category.record': 'Blocos musicais',
        'sound_category.weather': 'Clima',
        'sound_category.block': 'Blocos',
        'sound_category.hostile': 'Criaturas hostis',
        'sound_category.neutral': 'Criaturas inofensivas',
        'sound_category.player': 'Jogadores',
        'sound_category.ambient': 'Ambiente',
        'sound_category.voice': 'Voz/Diálogos',
      },
      'ru_RU': <String, String>{
        'sound_category.master': 'Общая громкость',
        'sound_category.music': 'Музыка',
        'sound_category.record': 'Музыкальные блоки',
        'sound_category.weather': 'Погода',
        'sound_category.block': 'Блоки',
        'sound_category.hostile': 'Враждебные мобы',
        'sound_category.neutral': 'Мирные мобы',
        'sound_category.player': 'Игроки',
        'sound_category.ambient': 'Окружение',
        'sound_category.voice': 'Диктор/Голос',
      },
      'tr_TR': <String, String>{
        'sound_category.master': 'Ana Ses',
        'sound_category.music': 'Müzik',
        'sound_category.record': 'Müzik/Nota Bloğu',
        'sound_category.weather': 'Hava Durumu',
        'sound_category.block': 'Bloklar',
        'sound_category.hostile': 'Saldırgan Canlılar',
        'sound_category.neutral': 'Dost Canlılar',
        'sound_category.player': 'Oyuncular',
        'sound_category.ambient': 'Çevresel',
        'sound_category.voice': 'Metin Okuyucu/Konuşma',
      },
      'vi_VI': <String, String>{
        'sound_category.master': 'Âm lượng tổng',
        'sound_category.music': 'Âm nhạc',
        'sound_category.record': 'Khối phát nhạc',
        'sound_category.weather': 'Thời tiết',
        'sound_category.block': 'Khối',
        'sound_category.hostile': 'Sinh vật ác',
        'sound_category.neutral': 'Sinh vật lành',
        'sound_category.player': 'Người chơi',
        'sound_category.ambient': 'Môi trường',
        'sound_category.voice': 'Giọng nói',
      },
      'zh_CN': <String, String>{
        'sound_category.master': '主音量',
        'sound_category.music': '音乐',
        'sound_category.record': '唱片机/音符盒',
        'sound_category.weather': '天气',
        'sound_category.block': '方块',
        'sound_category.hostile': '敌对生物',
        'sound_category.neutral': '友好生物',
        'sound_category.player': '玩家',
        'sound_category.ambient': '环境',
        'sound_category.voice': '复述功能/语音',
      },
      'zh_TW': <String, String>{
        'sound_category.master': '主音量',
        'sound_category.music': '音樂',
        'sound_category.record': '唱片機／音階盒',
        'sound_category.weather': '天氣',
        'sound_category.block': '方塊',
        'sound_category.hostile': '敵對生物',
        'sound_category.neutral': '友好生物',
        'sound_category.player': '玩家',
        'sound_category.ambient': '環境音效／環境',
        'sound_category.voice': '朗讀功能／語音',
      },
    };

const Map<String, List<String>> _skinHeadTranslationBans =
    <String, List<String>>{
      'de_DE': <String>['skinhead'],
      'fi_FI': <String>['nahkapää'],
      'he_IL': <String>['ראשי עור', 'ראש עור'],
      'ja-JP': <String>['スキンヘッド'],
      'zh_TW': <String>['進口皮頭', '皮膚頭'],
    };

const Map<String, List<String>> _customItemTranslationBans =
    <String, List<String>>{
      'de_DE': <String>['artikel', 'element'],
      'es_ES': <String>['artículo', 'elemento'],
      'fi_FI': <String>['tuote', 'nimike', 'kohde', 'alkio'],
      'fr_FR': <String>['article', 'élément'],
      'it_IT': <String>['articol', 'element'],
      'nl_NL': <String>['artikel', 'element'],
      'pt_PT': <String>['artigo'],
      'zh_TW': <String>['專案'],
    };

const Map<String, List<String>> _playerTranslationBans = <String, List<String>>{
  'es_ES': <String>['reproductor', 'reproductora'],
  'fi_FI': <String>['soitin', 'soittim'],
  'fr_FR': <String>['lecteur', 'lectrice'],
  'it_IT': <String>['lettore', 'lettrice'],
  'lt_LT': <String>['grotuv'],
  'pl_PL': <String>['odtwarzacz'],
  'he_IL': <String>['נגן'],
  'ja-JP': <String>['プレーヤー', '選手'],
  'ko_KR': <String>['선수'],
  'zh_CN': <String>['播放器', '球员'],
  'zh_TW': <String>['播放器', '球員'],
};

const Map<String, List<String>> _skinTranslationBans = <String, List<String>>{
  'es_ES': <String>['piel', 'máscara'],
  'fi_FI': <String>['iho', 'nahka'],
  'fr_FR': <String>['peau'],
  'it_IT': <String>['pelle'],
  'pt_PT': <String>['capa', 'pele'],
  'he_IL': <String>['עור'],
};

const Map<String, List<String>> _tickTranslationBans = <String, List<String>>{
  'de_DE': <String>['zeck', 'häkchen'],
  'es_ES': <String>['garrapat', 'marca de verificación'],
  'fi_FI': <String>['punk', 'valintamerk', 'rasti'],
  'fr_FR': <String>['tique', 'coch'],
  'he_IL': <String>['קרצי', 'סימונ', 'סמן'],
  'it_IT': <String>['zecc', 'spunta'],
  'ja-JP': <String>['チェックマーク', 'ダニ', 'カチカチ'],
  'ko_KR': <String>['선택', '진드기'],
  'lt_LT': <String>['erkė', 'varnel'],
  'nl_NL': <String>['teken', 'vink'],
  'pl_PL': <String>['kleszcz', 'znacznik', 'zaznacz'],
  'pt_PT': <String>['carraç', 'marcaç', 'marque'],
  'ru_RU': <String>['клещ', 'галоч'],
  'tr_TR': <String>['kene', 'onay işareti'],
  'vi_VI': <String>['bọ ve', 'dấu tích', 'đánh dấu'],
  'zh_CN': <String>['蜱', '勾选', '滴答', '滴答声', '刻度'],
  'zh_TW': <String>['蜱', '勾選', '滴答', '滴答聲', '刻度'],
};

const Map<String, List<String>> _pitchTranslationBans = <String, List<String>>{
  'he_IL': <String>['מגרש'],
};

const Map<String, List<String>> _hoverTranslationBans = <String, List<String>>{
  'de_DE': <String>['schweb'],
  'es_ES': <String>['flot'],
  'fi_FI': <String>['leiju'],
  'fr_FR': <String>['plané', 'flott'],
  'he_IL': <String>['ריחף'],
  'it_IT': <String>['alegg'],
  'ja-JP': <String>['ホバリングした'],
  'ko_KR': <String>['맴돌'],
  'lt_LT': <String>['sklandė'],
  'nl_NL': <String>['zweef'],
  'pl_PL': <String>['unosił'],
  'pt_PT': <String>['pairou'],
  'ru_RU': <String>['завис'],
  'tr_TR': <String>['havada asılı'],
  'vi_VI': <String>['lơ lửng'],
  'zh_CN': <String>['盘旋'],
  'zh_TW': <String>['盤旋'],
};

const Map<String, List<String>> _blockDistanceTranslationBans =
    <String, List<String>>{
      'de_DE': <String>['blockiert'],
      'es_ES': <String>['bloquea'],
      'fi_FI': <String>['estää'],
      'fr_FR': <String>['bloque '],
      'he_IL': <String>['חוסם', 'חסימות'],
      'it_IT': <String>['blocca'],
      'ja-JP': <String>['ブロックします'],
      'ko_KR': <String>['차단'],
      'lt_LT': <String>['blokuoja'],
      'nl_NL': <String>['blokkeert'],
      'pl_PL': <String>['blokuje'],
      'pt_PT': <String>['bloqueia'],
      'ru_RU': <String>['блокирует'],
      'tr_TR': <String>['engeller'],
      'vi_VI': <String>['chặn'],
      'zh_CN': <String>['阻止'],
      'zh_TW': <String>['阻止'],
    };

const Map<String, List<String>> _smeltTranslationBans = <String, List<String>>{
  'de_DE': <String>['riech'],
  'es_ES': <String>['oler'],
  'fi_FI': <String>['haist'],
  'fr_FR': <String>['sentir'],
  'it_IT': <String>['annus'],
  'nl_NL': <String>['ruik'],
  'pt_PT': <String>['cheir'],
};

const Map<String, List<String>> _brewTranslationBans = <String, List<String>>{
  'de_DE': <String>['kaffee', 'bier'],
  'es_ES': <String>['café', 'cerveza'],
  'fi_FI': <String>['kahv', 'olut'],
  'fr_FR': <String>['café', 'bière'],
  'it_IT': <String>['caffè', 'birra'],
  'nl_NL': <String>['koffie', 'bier'],
  'pt_PT': <String>['café', 'cerveja'],
};

const Map<String, String> _scoreboardGlossary = <String, String>{
  'de_DE': 'Scoreboard',
  'es_ES': 'Marcador',
  'fi_FI': 'Tulostaulu',
  'fr_FR': 'Scoreboard',
  'he_IL': 'לוח תוצאות',
  'it_IT': 'Scoreboard',
  'ja-JP': 'スコアボード',
  'ko_KR': '점수판',
  'lt_LT': 'Rezultatų lentelė',
  'nl_NL': 'Scorebord',
  'pl_PL': 'Tablica wyników',
  'pt_PT': 'Tabela de pontuação',
  'ru_RU': 'Таблица результатов',
  'tr_TR': 'Skor tablosu',
  'vi_VI': 'Bảng điểm',
  'zh_CN': '计分板',
  'zh_TW': '計分板',
};

const Map<String, String> _tablistGlossary = <String, String>{
  'de_DE': 'Tablist',
  'es_ES': 'Tablist',
  'fi_FI': 'Pelaajalista',
  'fr_FR': 'Tablist',
  'he_IL': 'רשימת שחקנים',
  'it_IT': 'Tablist',
  'ja-JP': 'タブリスト',
  'ko_KR': '플레이어 목록',
  'lt_LT': 'Žaidėjų sąrašas',
  'nl_NL': 'Tablist',
  'pl_PL': 'Lista graczy',
  'pt_PT': 'Tablist',
  'ru_RU': 'Список игроков',
  'tr_TR': 'Oyuncu listesi',
  'vi_VI': 'Danh sách người chơi',
  'zh_CN': '玩家列表',
  'zh_TW': '玩家列表',
};

const Map<String, String> _scoreboardLowerGlossary = <String, String>{
  'de_DE': 'Scoreboard',
  'es_ES': 'marcador',
  'fi_FI': 'tulostaulu',
  'fr_FR': 'scoreboard',
  'he_IL': 'לוח תוצאות',
  'it_IT': 'scoreboard',
  'ja-JP': 'スコアボード',
  'ko_KR': '점수판',
  'lt_LT': 'rezultatų lentelė',
  'nl_NL': 'scorebord',
  'pl_PL': 'tablica wyników',
  'pt_PT': 'tabela de pontuação',
  'ru_RU': 'таблица результатов',
  'tr_TR': 'skor tablosu',
  'vi_VI': 'bảng điểm',
  'zh_CN': '计分板',
  'zh_TW': '計分板',
};

const Map<String, String> _tablistLowerGlossary = <String, String>{
  'de_DE': 'Tablist',
  'es_ES': 'tablist',
  'fi_FI': 'pelaajalista',
  'fr_FR': 'tablist',
  'he_IL': 'רשימת שחקנים',
  'it_IT': 'tablist',
  'ja-JP': 'タブリスト',
  'ko_KR': '플레이어 목록',
  'lt_LT': 'žaidėjų sąrašas',
  'nl_NL': 'tablist',
  'pl_PL': 'lista graczy',
  'pt_PT': 'tablist',
  'ru_RU': 'список игроков',
  'tr_TR': 'oyuncu listesi',
  'vi_VI': 'danh sách người chơi',
  'zh_CN': '玩家列表',
  'zh_TW': '玩家列表',
};

const Map<String, String> _customItemGlossary = <String, String>{
  'de_DE': 'Benutzerdefinierter Gegenstand',
  'es_ES': 'Objeto personalizado',
  'fi_FI': 'Mukautettu esine',
  'fr_FR': 'Objet personnalisé',
  'he_IL': 'פריט מותאם אישית',
  'it_IT': 'Oggetto personalizzato',
  'ja-JP': 'カスタムアイテム',
  'ko_KR': '맞춤 아이템',
  'lt_LT': 'Pasirinktinis daiktas',
  'nl_NL': 'Aangepast voorwerp',
  'pl_PL': 'Niestandardowy przedmiot',
  'pt_PT': 'Item personalizado',
  'ru_RU': 'Пользовательский предмет',
  'tr_TR': 'Özel eşya',
  'vi_VI': 'Vật phẩm tùy chỉnh',
  'zh_CN': '自定义物品',
  'zh_TW': '自訂物品',
};

const Map<String, List<String>> _menuTranslationBans = <String, List<String>>{
  'nl_NL': <String>['menukaart'],
  'pt_PT': <String>['cardápio'],
};

const Map<String, List<String>> _panelTranslationBans = <String, List<String>>{
  'lt_LT': <String>['skydas'],
};

const Map<String, List<String>> _minecraftItemTranslationBans =
    <String, List<String>>{
      'de_DE': <String>['artikel', 'element'],
      'es_ES': <String>['artículo', 'elemento'],
      'fi_FI': <String>['tuote', 'kohde', 'nimike', 'alkio'],
      'fr_FR': <String>['article', 'élément'],
      'it_IT': <String>['articolo', 'elemento'],
      'ko_KR': <String>['품목', '항목'],
      'lt_LT': <String>['prekė', 'element'],
      'nl_NL': <String>['artikel'],
      'pt_PT': <String>['artigo'],
      'ru_RU': <String>['товар', 'элемент'],
      'tr_TR': <String>['öğe', 'ürün'],
      'vi_VI': <String>['mục', 'mặt hàng'],
      'zh_CN': <String>['项目', '商品'],
      'zh_TW': <String>['專案', '項目', '商品'],
      'pl_PL': <String>['element'],
    };

const Map<String, Set<String>> _minecraftItemDomainAllowlist =
    <String, Set<String>>{
      'vi_VI': <String>{
        'messages["Custom item catalog"]',
        'messages["Custom item catalog cleared."]',
        'messages["Import custom item catalog"]',
      },
    };

const Map<String, String> _itemGlossary = <String, String>{
  'de_DE': 'Gegenstand',
  'es_ES': 'Objeto',
  'fi_FI': 'Esine',
  'fr_FR': 'Objet',
  'he_IL': 'פריט',
  'it_IT': 'Oggetto',
  'ja-JP': 'アイテム',
  'ko_KR': '아이템',
  'lt_LT': 'Daiktas',
  'nl_NL': 'Voorwerp',
  'pl_PL': 'Przedmiot',
  'pt_PT': 'Item',
  'ru_RU': 'Предмет',
  'tr_TR': 'Eşya',
  'vi_VI': 'Vật phẩm',
  'zh_CN': '物品',
  'zh_TW': '物品',
};

const Map<String, Map<String, String>> _blockGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'Block': 'Block',
        'Blocks': 'Blöcke',
        'blocks': 'Blöcke',
      },
      'es_ES': <String, String>{
        'Block': 'Bloque',
        'Blocks': 'Bloques',
        'blocks': 'bloques',
      },
      'fi_FI': <String, String>{
        'Block': 'Lohko',
        'Blocks': 'Lohkot',
        'blocks': 'lohkot',
      },
      'fr_FR': <String, String>{
        'Block': 'Bloc',
        'Blocks': 'Blocs',
        'blocks': 'blocs',
      },
      'he_IL': <String, String>{
        'Block': 'בלוק',
        'Blocks': 'בלוקים',
        'blocks': 'בלוקים',
      },
      'it_IT': <String, String>{
        'Block': 'Blocco',
        'Blocks': 'Blocchi',
        'blocks': 'blocchi',
      },
      'ja-JP': <String, String>{
        'Block': 'ブロック',
        'Blocks': 'ブロック',
        'blocks': 'ブロック',
      },
      'ko_KR': <String, String>{'Block': '블록', 'Blocks': '블록', 'blocks': '블록'},
      'lt_LT': <String, String>{
        'Block': 'Blokas',
        'Blocks': 'Blokai',
        'blocks': 'blokai',
      },
      'nl_NL': <String, String>{
        'Block': 'Blok',
        'Blocks': 'Blokken',
        'blocks': 'blokken',
      },
      'pl_PL': <String, String>{
        'Block': 'Blok',
        'Blocks': 'Bloki',
        'blocks': 'bloki',
      },
      'pt_PT': <String, String>{
        'Block': 'Bloco',
        'Blocks': 'Blocos',
        'blocks': 'blocos',
      },
      'ru_RU': <String, String>{
        'Block': 'Блок',
        'Blocks': 'Блоки',
        'blocks': 'блоки',
      },
      'tr_TR': <String, String>{
        'Block': 'Blok',
        'Blocks': 'Bloklar',
        'blocks': 'bloklar',
      },
      'vi_VI': <String, String>{
        'Block': 'Khối',
        'Blocks': 'Các khối',
        'blocks': 'các khối',
      },
      'zh_CN': <String, String>{'Block': '方块', 'Blocks': '方块', 'blocks': '方块'},
      'zh_TW': <String, String>{'Block': '方塊', 'Blocks': '方塊', 'blocks': '方塊'},
    };

const Map<String, Map<String, String>> _tickGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{'Tick': 'Tick', 'ticks': 'Ticks'},
      'es_ES': <String, String>{'Tick': 'Tick', 'ticks': 'ticks'},
      'fi_FI': <String, String>{'Tick': 'Pelitikki', 'ticks': 'pelitikit'},
      'fr_FR': <String, String>{'Tick': 'Tick', 'ticks': 'ticks'},
      'he_IL': <String, String>{'Tick': 'טיק', 'ticks': 'טיקים'},
      'it_IT': <String, String>{'Tick': 'Tick', 'ticks': 'tick'},
      'ja-JP': <String, String>{'Tick': 'ティック', 'ticks': 'ティック'},
      'ko_KR': <String, String>{'Tick': '틱', 'ticks': '틱'},
      'lt_LT': <String, String>{'Tick': 'Tiksas', 'ticks': 'tiksai'},
      'nl_NL': <String, String>{'Tick': 'Tick', 'ticks': 'ticks'},
      'pl_PL': <String, String>{'Tick': 'Tick', 'ticks': 'ticki'},
      'pt_PT': <String, String>{'Tick': 'Tick', 'ticks': 'ticks'},
      'ru_RU': <String, String>{'Tick': 'Тик', 'ticks': 'тики'},
      'tr_TR': <String, String>{'Tick': 'Tik', 'ticks': 'tikler'},
      'vi_VI': <String, String>{'Tick': 'Tick', 'ticks': 'tick'},
      'zh_CN': <String, String>{'Tick': '游戏刻', 'ticks': '游戏刻'},
      'zh_TW': <String, String>{'Tick': '遊戲刻', 'ticks': '遊戲刻'},
    };

const Map<String, String> _entryGlossary = <String, String>{
  'de_DE': 'Eintrag',
  'es_ES': 'Entrada',
  'fi_FI': 'Merkintä',
  'fr_FR': 'Entrée',
  'he_IL': 'רשומה',
  'it_IT': 'Voce',
  'ja-JP': '項目',
  'ko_KR': '항목',
  'lt_LT': 'Įrašas',
  'nl_NL': 'Vermelding',
  'pl_PL': 'Wpis',
  'pt_PT': 'Entrada',
  'ru_RU': 'Запись',
  'tr_TR': 'Kayıt',
  'vi_VI': 'Mục',
  'zh_CN': '条目',
  'zh_TW': '條目',
};

const Map<String, String> _entriesGlossary = <String, String>{
  'de_DE': 'Einträge',
  'es_ES': 'Entradas',
  'fi_FI': 'Merkinnät',
  'fr_FR': 'Entrées',
  'he_IL': 'רשומות',
  'it_IT': 'Voci',
  'ja-JP': '項目',
  'ko_KR': '항목',
  'lt_LT': 'Įrašai',
  'nl_NL': 'Vermeldingen',
  'pl_PL': 'Wpisy',
  'pt_PT': 'Entradas',
  'ru_RU': 'Записи',
  'tr_TR': 'Kayıtlar',
  'vi_VI': 'Các mục',
  'zh_CN': '条目',
  'zh_TW': '條目',
};

const Map<String, Map<String, String>> _previewSimMinecraftGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'Furnace minecart': 'Antriebslore',
        'Hopper minecart': 'Trichterlore',
        'Music disc': 'Schallplatte',
      },
      'es_ES': <String, String>{
        'Furnace minecart': 'Vagoneta con horno',
        'Hopper minecart': 'Vagoneta con tolva',
        'Music disc': 'Disco de música',
      },
      'fi_FI': <String, String>{
        'Furnace minecart': 'Moottoroitu kaivosvaunu',
        'Hopper minecart': 'Suppilokaivosvaunu',
        'Music disc': 'Musiikkilevy',
      },
      'fr_FR': <String, String>{
        'Furnace minecart': 'Wagonnet motorisé',
        'Hopper minecart': 'Wagonnet à entonnoir',
        'Music disc': 'Disque',
      },
      'he_IL': <String, String>{
        'Furnace minecart': 'קרונית עם תנור',
        'Hopper minecart': 'קרונית עם משפך',
        'Music disc': 'דיסק מוזיקה',
      },
      'it_IT': <String, String>{
        'Furnace minecart': 'Vagonetto con fornace',
        'Hopper minecart': 'Vagonetto con tramoggia',
        'Music disc': 'Disco musicale',
      },
      'ja-JP': <String, String>{
        'Furnace minecart': 'かまど付きのトロッコ',
        'Hopper minecart': 'ホッパー付きのトロッコ',
        'Music disc': 'レコード',
      },
      'ko_KR': <String, String>{
        'Furnace minecart': '화로가 실린 광산 수레',
        'Hopper minecart': '호퍼가 실린 광산 수레',
        'Music disc': '음반',
      },
      'lt_LT': <String, String>{
        'Furnace minecart': 'Vagonėlis su krosnimi',
        'Hopper minecart': 'Vagonėlis su piltuvu',
        'Music disc': 'Muzikos diskas',
      },
      'nl_NL': <String, String>{
        'Furnace minecart': 'Mijnkar met oven',
        'Hopper minecart': 'Mijnkar met trechter',
        'Music disc': 'Muziekplaat',
      },
      'pl_PL': <String, String>{
        'Furnace minecart': 'Napędzany wagonik',
        'Hopper minecart': 'Wagonik z lejem',
        'Music disc': 'Płyta muzyczna',
      },
      'pt_PT': <String, String>{
        'Furnace minecart': 'Carrinho de Mina com Fornalha',
        'Hopper minecart': 'Carrinho de Mina com Funil',
        'Music disc': 'Disco de Música',
      },
      'ru_RU': <String, String>{
        'Furnace minecart': 'Самоходная вагонетка',
        'Hopper minecart': 'Загрузочная вагонетка',
        'Music disc': 'Пластинка',
      },
      'tr_TR': <String, String>{
        'Furnace minecart': 'Ocaklı Vagon',
        'Hopper minecart': 'Hunili Vagon',
        'Music disc': 'Müzik Diski',
      },
      'vi_VI': <String, String>{
        'Furnace minecart': 'Xe mỏ có lò nung',
        'Hopper minecart': 'Xe mỏ có phễu',
        'Music disc': 'Đĩa nhạc',
      },
      'zh_CN': <String, String>{
        'Furnace minecart': '动力矿车',
        'Hopper minecart': '漏斗矿车',
        'Music disc': '音乐唱片',
      },
      'zh_TW': <String, String>{
        'Furnace minecart': '熔爐礦車',
        'Hopper minecart': '漏斗礦車',
        'Music disc': '唱片',
      },
    };

const Map<String, String> _slotGlossary = <String, String>{
  'de_DE': 'Slot',
  'es_ES': 'Casilla',
  'fi_FI': 'Paikka',
  'fr_FR': 'Emplacement',
  'he_IL': 'משבצת',
  'it_IT': 'Slot',
  'ja-JP': 'スロット',
  'ko_KR': '슬롯',
  'lt_LT': 'Vieta',
  'nl_NL': 'Vak',
  'pl_PL': 'Miejsce',
  'pt_PT': 'Espaço',
};

const Map<String, String> _playerHeadGlossary = <String, String>{
  'de_DE': 'Spielerkopf',
  'es_ES': 'Cabeza de jugador',
  'fi_FI': 'Pelaajan pää',
  'fr_FR': 'Tête de joueur',
  'he_IL': 'ראש שחקן',
  'it_IT': 'Testa di giocatore',
  'ja-JP': 'プレイヤーの頭',
  'ko_KR': '플레이어 머리',
  'lt_LT': 'Žaidėjo galva',
  'nl_NL': 'Spelershoofd',
  'pl_PL': 'Głowa gracza',
  'pt_PT': 'Cabeça de Jogador',
  'ru_RU': 'Голова игрока',
  'tr_TR': 'Oyuncu Kafası',
  'vi_VI': 'Đầu người chơi',
  'zh_CN': '玩家头颅',
  'zh_TW': '玩家頭顱',
};

const Map<String, Map<String, String>> _shortUiLabelGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'Push': 'Push',
        'Replace': 'Ersetzen',
        'Spawn': 'Erzeugen',
        'Permissions': 'Berechtigungen',
        'Radius': 'Radius',

        'View': 'Ansicht',
        'Item id': 'Gegenstands-ID',
      },
      'es_ES': <String, String>{
        'Push': 'Añadir',
        'Replace': 'Reemplazar',
        'Spawn': 'Generar',
        'Permissions': 'Permisos',
        'Radius': 'Radio',

        'View': 'Vista',
        'Item id': 'ID del objeto',
      },
      'fi_FI': <String, String>{
        'Push': 'Lisää pinoon',
        'Replace': 'Korvaa',
        'Spawn': 'Luo',
        'Permissions': 'Oikeudet',
        'Radius': 'Säde',

        'View': 'Näkymä',
        'Item id': 'Esineen tunnus',
        'Help': 'Ohje',
      },
      'fr_FR': <String, String>{
        'Push': 'Empiler',
        'Replace': 'Remplacer',
        'Spawn': 'Générer',
        'Permissions': 'Autorisations',
        'Radius': 'Rayon',

        'View': 'Vue',
      },
      'he_IL': <String, String>{
        'Push': 'דחיפה',
        'Replace': 'החלפה',
        'Spawn': 'הופעה',
        'Radius': 'רדיוס',

        'View': 'תצוגה',
      },
      'it_IT': <String, String>{
        'Push': 'Aggiungi',
        'Replace': 'Sostituisci',
        'Spawn': 'Genera',
        'Permissions': 'Permessi',
        'Radius': 'Raggio',

        'View': 'Vista',
        'Item id': 'ID oggetto',
        'File': 'File',

        'Default items': 'Oggetti predefiniti',
      },
      'ja-JP': <String, String>{
        'Push': 'プッシュ',
        'Replace': '置換',
        'Spawn': '出現',
        'Permissions': '権限',
        'Radius': '半径',

        'View': '表示',
      },
      'ko_KR': <String, String>{
        'Push': '푸시',
        'Replace': '교체',
        'Spawn': '생성',
        'Permissions': '권한',
        'Radius': '반경',

        'View': '보기',
      },
      'lt_LT': <String, String>{
        'Push': 'Stumti',
        'Replace': 'Pakeisti',
        'Spawn': 'Atsiradimas',

        'View': 'Rodinys',
      },
      'nl_NL': <String, String>{
        'Push': 'Toevoegen',
        'Replace': 'Vervangen',
        'Spawn': 'Genereren',
        'Permissions': 'Rechten',
        'Radius': 'Straal',

        'View': 'Weergave',
        'Item id': 'Voorwerp-ID',

        'Default items': 'Standaardvoorwerpen',
      },
      'pl_PL': <String, String>{
        'Push': 'Dodaj na stos',
        'Replace': 'Zastąp',
        'Spawn': 'Pojawienie się',

        'View': 'Widok',
      },
      'pt_PT': <String, String>{
        'Push': 'Adicionar',
        'Replace': 'Substituir',
        'Spawn': 'Gerar',
        'Permissions': 'Permissões',
        'Radius': 'Raio',

        'View': 'Vista',
        'Gloss Editor': 'Editor do Gloss',

        'Default items': 'Itens predefinidos',
      },
      'ru_RU': <String, String>{
        'Push': 'Добавить',
        'Replace': 'Заменить',
        'Spawn': 'Создать',
        'Permissions': 'Разрешения',
        'Radius': 'Радиус',

        'View': 'Вид',
        'Gloss Editor': 'Редактор Gloss',

        'Default items': 'Предметы по умолчанию',
      },
      'tr_TR': <String, String>{
        'Push': 'Ekle',
        'Replace': 'Değiştir',
        'Spawn': 'Oluştur',
        'Permissions': 'İzinler',
        'Radius': 'Yarıçap',

        'View': 'Görünüm',
        'Item id': 'Eşya kimliği',
        'Gloss Editor': 'Gloss Editörü',

        'Default items': 'Varsayılan eşyalar',
      },
      'vi_VI': <String, String>{
        'Push': 'Đẩy vào',
        'Replace': 'Thay thế',
        'Spawn': 'Sinh ra',
        'Permissions': 'Quyền',
        'Radius': 'Bán kính',

        'View': 'Chế độ xem',
        'Item id': 'ID vật phẩm',
        'Gloss Editor': 'Trình chỉnh sửa Gloss',

        'Default items': 'Vật phẩm mặc định',
      },
      'zh_CN': <String, String>{
        'Push': '推入',
        'Replace': '替换',
        'Spawn': '生成',

        'View': '视图',
      },
      'zh_TW': <String, String>{
        'Push': '推入',
        'Replace': '取代',
        'Spawn': '生成',

        'View': '檢視',
      },
    };

const Map<String, Map<String, String>> _menuGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{'Menu': 'Menü', 'menu': 'Menü'},
      'es_ES': <String, String>{'Menu': 'Menú', 'menu': 'menú'},
      'fi_FI': <String, String>{'Menu': 'Valikko', 'menu': 'valikko'},
      'fr_FR': <String, String>{'Menu': 'Menu', 'menu': 'menu'},
      'he_IL': <String, String>{'Menu': 'תפריט', 'menu': 'תפריט'},
      'it_IT': <String, String>{'Menu': 'Menu', 'menu': 'menu'},
      'ja-JP': <String, String>{'Menu': 'メニュー', 'menu': 'メニュー'},
      'ko_KR': <String, String>{'Menu': '메뉴', 'menu': '메뉴'},
      'lt_LT': <String, String>{'Menu': 'Meniu', 'menu': 'meniu'},
      'nl_NL': <String, String>{'Menu': 'Menu', 'menu': 'menu'},
      'pl_PL': <String, String>{'Menu': 'Menu', 'menu': 'menu'},
      'pt_PT': <String, String>{'Menu': 'Menu', 'menu': 'menu'},
      'ru_RU': <String, String>{'Menu': 'Меню', 'menu': 'меню'},
      'tr_TR': <String, String>{'Menu': 'Menü', 'menu': 'menü'},
      'vi_VI': <String, String>{'Menu': 'Trình đơn', 'menu': 'trình đơn'},
      'zh_CN': <String, String>{'Menu': '菜单', 'menu': '菜单'},
      'zh_TW': <String, String>{'Menu': '選單', 'menu': '選單'},
    };

const Map<String, Map<String, String>> _panelGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{'Panel': 'Bedienfeld', 'panel': 'Bedienfeld'},
      'es_ES': <String, String>{'Panel': 'Panel', 'panel': 'panel'},
      'fi_FI': <String, String>{'Panel': 'Paneeli', 'panel': 'paneeli'},
      'fr_FR': <String, String>{'Panel': 'Panneau', 'panel': 'panneau'},
      'he_IL': <String, String>{'Panel': 'לוח', 'panel': 'לוח'},
      'it_IT': <String, String>{'Panel': 'Pannello', 'panel': 'pannello'},
      'ja-JP': <String, String>{'Panel': 'パネル', 'panel': 'パネル'},
      'ko_KR': <String, String>{'Panel': '패널', 'panel': '패널'},
      'lt_LT': <String, String>{'Panel': 'Skydelis', 'panel': 'skydelis'},
      'nl_NL': <String, String>{'Panel': 'Paneel', 'panel': 'paneel'},
      'pl_PL': <String, String>{'Panel': 'Panel', 'panel': 'panel'},
      'pt_PT': <String, String>{'Panel': 'Painel', 'panel': 'painel'},
      'ru_RU': <String, String>{'Panel': 'Панель', 'panel': 'панель'},
      'tr_TR': <String, String>{'Panel': 'Panel', 'panel': 'panel'},
      'vi_VI': <String, String>{
        'Panel': 'Bảng điều khiển',
        'panel': 'bảng điều khiển',
      },
      'zh_CN': <String, String>{'Panel': '面板', 'panel': '面板'},
      'zh_TW': <String, String>{'Panel': '面板', 'panel': '面板'},
    };

const Map<String, Map<String, String>> _ambiguousLabelGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'Billboard': 'Ausrichtung',
        'Roll': 'Rollwinkel',
        'Yaw': 'Gierwinkel',
        'Scale': 'Skalierung',
        'Offset': 'Versatz',
        'Light': 'Hell',
        'Light level': 'Lichtstufe',
      },
      'es_ES': <String, String>{
        'Billboard': 'Orientación',
        'Roll': 'Alabeo',
        'Yaw': 'Rotación horizontal',
        'Scale': 'Escala',
        'Offset': 'Desplazamiento',
        'Light': 'Claro',
        'Light level': 'Nivel de luz',
      },
      'fi_FI': <String, String>{
        'Billboard': 'Katselusuunta',
        'Roll': 'Kallistuskulma',
        'Yaw': 'Kiertokulma',
        'Scale': 'Skaalaus',
        'Offset': 'Siirtymä',
        'Light': 'Vaalea',
        'Light level': 'Valaistustaso',
      },
      'fr_FR': <String, String>{
        'Billboard': 'Orientation',
        'Roll': 'Roulis',
        'Yaw': 'Lacet',
        'Scale': 'Échelle',
        'Offset': 'Décalage',
        'Light': 'Clair',
        'Light level': 'Niveau de lumière',
      },
      'he_IL': <String, String>{
        'Billboard': 'מצב פנייה',
        'Roll': 'גלגול',
        'Yaw': 'סבסוב',
        'Scale': 'קנה מידה',
        'Offset': 'היסט',
        'Light': 'בהיר',
        'Light level': 'רמת אור',
      },
      'it_IT': <String, String>{
        'Billboard': 'Orientamento',
        'Roll': 'Rollio',
        'Yaw': 'Imbardata',
        'Scale': 'Scala',
        'Offset': 'Scostamento',
        'Light': 'Chiaro',
        'Light level': 'Livello di luce',
      },
      'ja-JP': <String, String>{
        'Billboard': 'ビルボード',
        'Roll': 'ロール',
        'Yaw': 'ヨー',
        'Scale': 'スケール',
        'Offset': 'オフセット',
        'Light': 'ライト',
        'Light level': '光レベル',
      },
      'ko_KR': <String, String>{
        'Billboard': '빌보드',
        'Roll': '롤',
        'Yaw': '요',
        'Scale': '크기 조정',
        'Offset': '오프셋',
        'Light': '라이트',
        'Light level': '조명 수준',
      },
      'lt_LT': <String, String>{
        'Billboard': 'Orientacija',
        'Roll': 'Posvyrio kampas',
        'Yaw': 'Posūkis',
        'Scale': 'Mastelis',
        'Offset': 'Poslinkis',
        'Light': 'Šviesi',
        'Light level': 'Apšvietimo lygis',
      },
      'nl_NL': <String, String>{
        'Billboard': 'Oriëntatie',
        'Roll': 'Rolhoek',
        'Yaw': 'Gierhoek',
        'Scale': 'Schaal',
        'Offset': 'Verschuiving',
        'Light': 'Licht',
        'Light level': 'Lichtniveau',
      },
      'pl_PL': <String, String>{
        'Billboard': 'Tryb zwrócenia',
        'Roll': 'Przechylenie',
        'Yaw': 'Odchylenie',
        'Scale': 'Skala',
        'Offset': 'Przesunięcie',
        'Light': 'Jasny',
        'Light level': 'Poziom światła',
      },
      'pt_PT': <String, String>{
        'Billboard': 'Orientação',
        'Roll': 'Rolamento',
        'Yaw': 'Rotação horizontal',
        'Scale': 'Escala',
        'Offset': 'Deslocamento',
        'Light': 'Claro',
        'Light level': 'Nível de luz',
      },
      'ru_RU': <String, String>{
        'Billboard': 'Ориентация',
        'Roll': 'Крен',
        'Yaw': 'Рыскание',
        'Scale': 'Масштаб',
        'Offset': 'Смещение',
        'Light': 'Светлая',
        'Light level': 'Уровень освещения',
      },
      'tr_TR': <String, String>{
        'Billboard': 'Yönelim',
        'Roll': 'Yatış',
        'Yaw': 'Yatay dönüş',
        'Scale': 'Ölçek',
        'Offset': 'Ofset',
        'Light': 'Açık',
        'Light level': 'Işık seviyesi',
      },
      'vi_VI': <String, String>{
        'Billboard': 'Hướng mặt',
        'Roll': 'Góc nghiêng',
        'Yaw': 'Góc xoay ngang',
        'Scale': 'Tỷ lệ',
        'Offset': 'Độ lệch',
        'Light': 'Sáng',
        'Light level': 'Mức ánh sáng',
      },
      'zh_CN': <String, String>{
        'Billboard': '朝向模式',
        'Roll': '横滚',
        'Yaw': '偏航',
        'Scale': '缩放',
        'Offset': '偏移',
        'Light': '浅色',
        'Light level': '光照等级',
      },
      'zh_TW': <String, String>{
        'Billboard': '朝向模式',
        'Roll': '橫滾',
        'Yaw': '偏航',
        'Scale': '縮放',
        'Offset': '偏移',
        'Light': '淺色',
        'Light level': '光照等級',
      },
    };

const Map<String, Map<String, String>> _finalActionGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'Home': 'Startseite',
        'Duplicate': 'Duplizieren',
        'Move': 'Verschieben',
        'Reset': 'Zurücksetzen',
        'Import': 'Importieren',
        'Action': 'Aktion',
        'Actions': 'Aktionen',
      },
      'es_ES': <String, String>{
        'Home': 'Inicio',
        'Duplicate': 'Duplicar',
        'Move': 'Mover',
        'Reset': 'Restablecer',
        'Import': 'Importar',
        'Action': 'Acción',
        'Actions': 'Acciones',
      },
      'fi_FI': <String, String>{
        'Home': 'Aloitus',
        'Duplicate': 'Monista',
        'Move': 'Siirrä',
        'Reset': 'Palauta',
        'Import': 'Tuo',
        'Action': 'Toiminto',
        'Actions': 'Toiminnot',
      },
      'fr_FR': <String, String>{
        'Home': 'Accueil',
        'Duplicate': 'Dupliquer',
        'Move': 'Déplacer',
        'Reset': 'Réinitialiser',
        'Import': 'Importer',
        'Action': 'Action',
        'Actions': 'Actions',
      },
      'he_IL': <String, String>{
        'Home': 'בית',
        'Duplicate': 'שכפל',
        'Move': 'העבר',
        'Reset': 'אפס',
        'Import': 'ייבוא',
        'Action': 'פעולה',
        'Actions': 'פעולות',
      },
      'it_IT': <String, String>{
        'Home': 'Pagina iniziale',
        'Duplicate': 'Duplica',
        'Move': 'Sposta',
        'Reset': 'Ripristina',
        'Import': 'Importa',
        'Action': 'Azione',
        'Actions': 'Azioni',
      },
      'ja-JP': <String, String>{
        'Home': 'ホーム',
        'Duplicate': '複製',
        'Move': '移動',
        'Reset': 'リセット',
        'Import': 'インポート',
        'Action': 'アクション',
        'Actions': 'アクション',
      },
      'ko_KR': <String, String>{
        'Home': '홈',
        'Duplicate': '복제',
        'Move': '이동',
        'Reset': '재설정',
        'Import': '가져오기',
        'Export': '내보내기',
        'Action': '액션',
        'Actions': '액션',
      },
      'lt_LT': <String, String>{
        'Home': 'Pradžia',
        'Duplicate': 'Dubliuoti',
        'Move': 'Perkelti',
        'Reset': 'Atkurti',
        'Import': 'Importuoti',
        'Action': 'Veiksmas',
        'Actions': 'Veiksmai',
      },
      'nl_NL': <String, String>{
        'Home': 'Start',
        'Duplicate': 'Dupliceren',
        'Move': 'Verplaatsen',
        'Reset': 'Herstellen',
        'Import': 'Importeren',
        'Action': 'Actie',
        'Actions': 'Acties',
      },
      'pl_PL': <String, String>{
        'Home': 'Strona główna',
        'Duplicate': 'Duplikuj',
        'Move': 'Przenieś',
        'Reset': 'Resetuj',
        'Import': 'Importuj',
        'Action': 'Akcja',
        'Actions': 'Akcje',
      },
      'pt_PT': <String, String>{
        'Home': 'Início',
        'Duplicate': 'Duplicar',
        'Move': 'Mover',
        'Reset': 'Repor',
        'Import': 'Importar',
        'Action': 'Ação',
        'Actions': 'Ações',
      },
      'ru_RU': <String, String>{
        'Home': 'Главная',
        'Duplicate': 'Дублировать',
        'Move': 'Переместить',
        'Reset': 'Сбросить',
        'Import': 'Импортировать',
        'Action': 'Действие',
        'Actions': 'Действия',
      },
      'tr_TR': <String, String>{
        'Home': 'Ana sayfa',
        'Duplicate': 'Çoğalt',
        'Move': 'Taşı',
        'Reset': 'Sıfırla',
        'Import': 'İçe aktar',
        'Action': 'Eylem',
        'Actions': 'Eylemler',
      },
      'vi_VI': <String, String>{
        'Home': 'Trang chủ',
        'Duplicate': 'Nhân bản',
        'Move': 'Di chuyển',
        'Reset': 'Đặt lại',
        'Import': 'Nhập',
        'Action': 'Hành động',
        'Actions': 'Hành động',
      },
      'zh_CN': <String, String>{
        'Home': '主页',
        'Duplicate': '复制',
        'Move': '移动',
        'Reset': '重置',
        'Import': '导入',
        'Action': '操作',
        'Actions': '操作',
      },
      'zh_TW': <String, String>{
        'Home': '首頁',
        'Duplicate': '複製',
        'Move': '移動',
        'Reset': '重置',
        'Import': '匯入',
        'Action': '動作',
        'Actions': '動作',
      },
    };

const Map<String, Map<String, String>> _semanticUiGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{
        'Clip': 'Clip',
        'Clips': 'Clips',
        'Close on death': 'Beim Tod schließen',
        'Close on teleport': 'Beim Teleportieren schließen',
        'Collision planes': 'Kollisionsflächen',
        'Count': 'Anzahl',
        'Cull height': 'Ausblendhöhe',
        'Cull width': 'Ausblendbreite',
        'Culling height': 'Ausblendhöhe',
        'Culling width': 'Ausblendbreite',

        'Property map': 'Eigenschaftstabelle',
        'Well color': 'Farbmulde',

        'Easing': 'Interpolationskurve',

        'Snap': 'Rasterfang',

        'Disabled worlds': 'Deaktivierte Welten',
        'Frame': 'Frame',
        'Frames': 'Frames',
      },
      'es_ES': <String, String>{
        'Clip': 'Clip',
        'Close on death': 'Cerrar al morir',
        'Close on teleport': 'Cerrar al teletransportarse',
        'Collision planes': 'Planos de colisión',
        'Count': 'Cantidad',
        'Cull height': 'Altura de recorte',
        'Cull width': 'Anchura de recorte',
        'Culling height': 'Altura de recorte',
        'Culling width': 'Anchura de recorte',
        'Well color': 'Color del hueco',

        'Easing': 'Suavizado',

        'Snap': 'Ajuste',

        'Disabled worlds': 'Mundos deshabilitados',

        'Frame': 'Fotograma',
        'Frames': 'Fotogramas',
      },
      'fi_FI': <String, String>{
        'Close on death': 'Sulje kuollessa',
        'Close on teleport': 'Sulje teleportattaessa',
        'Collision planes': 'Törmäystasot',
        'Count': 'Määrä',
        'Cull height': 'Rajauskorkeus',
        'Cull width': 'Rajausleveys',
        'Culling height': 'Rajauskorkeus',
        'Culling width': 'Rajausleveys',

        'Property map': 'Ominaisuustaulukko',
        'Well color': 'Värisyvennyksen väri',

        'Easing': 'Liikkeen pehmennys',
        'Snap': 'Kohdistus',
        'Type': 'Tyyppi',

        'Disabled worlds': 'Käytöstä poistetut maailmat',
        'Frame': 'Ruutu',
        'Frames': 'Ruudut',
      },
      'fr_FR': <String, String>{
        'Clip': 'Clip',
        'Clips': 'Clips',
        'Collision planes': 'Plans de collision',
        'Count': 'Nombre',
        'Cull height': 'Hauteur de masquage',
        'Cull width': 'Largeur de masquage',
        'Culling height': 'Hauteur de masquage',
        'Culling width': 'Largeur de masquage',
        'Property map': 'Table de propriétés',
        'Well color': 'Couleur du renfoncement',

        'Easing': 'Interpolation',

        'Snap': 'Magnétisme',
        'Type': 'Type',

        'Disabled worlds': 'Mondes désactivés',

        'Frame': 'Image',
        'Frames': 'Images',
      },
      'it_IT': <String, String>{
        'Close on death': 'Chiudi alla morte',
        'Close on teleport': 'Chiudi al teletrasporto',
        'Collision planes': 'Piani di collisione',
        'Count': 'Quantità',
        'Cull height': 'Altezza di ritaglio',
        'Cull width': 'Larghezza di ritaglio',
        'Culling height': 'Altezza di ritaglio',
        'Culling width': 'Larghezza di ritaglio',

        'Well color': 'Colore dell’incavo',

        'Easing': 'Interpolazione',

        'Snap': 'Aggancio',
        'Type': 'Tipo',

        'Disabled worlds': 'Mondi disabilitati',
        'Duplicate': 'Duplica',
        'Export': 'Esporta',
        'Move': 'Sposta',
        'Frame': 'Fotogramma',
        'Frames': 'Fotogrammi',
      },
      'nl_NL': <String, String>{
        'Clip': 'Clip',
        'Clips': 'Clips',
        'Collision planes': 'Botsingsvlakken',
        'Count': 'Aantal',
        'Cull height': 'Uitsnijhoogte',
        'Cull width': 'Uitsnijbreedte',
        'Culling height': 'Uitsnijhoogte',
        'Culling width': 'Uitsnijbreedte',

        'Property map': 'Eigenschappentabel',
        'Well color': 'Kleurvak',

        'Easing': 'Versnellingscurve',

        'Snap': 'Uitlijnen',
        'Type': 'Type',
        'Duplicate': 'Dupliceren',

        'Frame': 'Frame',
        'Frames': 'Frames',
      },
      'he_IL': <String, String>{
        'Clear': 'נקה',
        'Play': 'הפעל',
        'Condition': 'תנאי',
        'Block light': 'תאורת בלוק',
        'message player': 'שלח הודעה לשחקן',
        'run': 'הרץ',

        'Close on death': 'סגור בעת מוות',
        'Close on teleport': 'סגור בעת טלפורטציה',
        'Collision planes': 'מישורי התנגשות',
        'Count': 'כמות',
        'Cull height': 'גובה אזור ההסתרה',
        'Cull width': 'רוחב אזור ההסתרה',
        'Property map': 'מפת מאפיינים',
        'Well color': 'צבע השקע',

        'Easing': 'עקומת תנועה',

        'Type': 'סוג',

        'Disabled worlds': 'עולמות מושבתים',
        'Frame': 'פריים',
        'Frames': 'פריימים',
      },
      'ja-JP': <String, String>{
        'Play': '再生',
        'Condition': '条件',
        'Block light': 'ブロックの明るさ',
        'message player': 'プレイヤーにメッセージを送信',
        'run': '実行',

        'Close on death': '死亡時に閉じる',
        'Cull height': 'カリング高さ',
        'Cull width': 'カリング幅',

        'Property map': 'プロパティマップ',
        'Well color': 'くぼみの色',

        'Disabled worlds': '無効化されたワールド',
      },
      'ko_KR': <String, String>{
        'Play': '재생',
        'Condition': '조건',
        'Block light': '블록 밝기',
        'message player': '플레이어에게 메시지 보내기',
        'run': '실행',

        'Close on death': '사망 시 닫기',
        'Cull height': '컬링 높이',
        'Cull width': '컬링 너비',

        'Property map': '속성 맵',
        'Well color': '홈 색상',

        'Easing': '이징',

        'Disabled worlds': '비활성화된 월드',
      },
      'lt_LT': <String, String>{
        'Clear': 'Išvalyti',
        'Play': 'Leisti',
        'Condition': 'Sąlyga',
        'Block light': 'Bloko šviesa',
        'message player': 'siųsti žinutę žaidėjui',

        'Close on death': 'Uždaryti mirus',
        'Close on teleport': 'Uždaryti teleportuojantis',
        'Collision planes': 'Susidūrimo plokštumos',
        'Count': 'Kiekis',
        'Cull height': 'Atvaizdavimo ribos aukštis',
        'Cull width': 'Atvaizdavimo ribos plotis',
        'Property map': 'Savybių lentelė',
        'Well color': 'Įdubos spalva',

        'Easing': 'Judesio kreivė',

        'Snap': 'Pritraukimas',

        'Disabled worlds': 'Išjungti pasauliai',
        'Frame': 'Kadras',
        'Frames': 'Kadrai',
      },
      'pl_PL': <String, String>{
        'Clear': 'Wyczyść',
        'Play': 'Odtwórz',
        'Condition': 'Warunek',
        'Block light': 'Światło blokowe',
        'message player': 'wyślij wiadomość graczowi',
        'run': 'uruchom',

        'Close on death': 'Zamknij po śmierci',
        'Close on teleport': 'Zamknij przy teleportacji',
        'Collision planes': 'Płaszczyzny kolizji',
        'Count': 'Liczba',
        'Cull height': 'Wysokość obszaru renderowania',
        'Cull width': 'Szerokość obszaru renderowania',

        'Property map': 'Mapa właściwości',
        'Well color': 'Kolor zagłębienia',

        'Easing': 'Krzywa animacji',

        'Snap': 'Przyciąganie',
        'Type': 'Typ',

        'Disabled worlds': 'Wyłączone światy',
        'Frame': 'Klatka',
        'Frames': 'Klatki',
      },
      'pt_PT': <String, String>{
        'Play': 'Reproduzir',
        'Condition': 'Condição',
        'Block light': 'Luz do bloco',
        'message player': 'enviar mensagem ao jogador',
        'run': 'executar',

        'Clip': 'Clipe',
        'Clips': 'Clipes',
        'Close on death': 'Fechar ao morrer',
        'Close on teleport': 'Fechar ao teletransportar',
        'Collision planes': 'Planos de colisão',
        'Count': 'Quantidade',
        'Cull height': 'Altura de recorte',
        'Cull width': 'Largura de recorte',
        'Culling height': 'Altura de recorte',
        'Culling width': 'Largura de recorte',

        'Property map': 'Mapa de propriedades',
        'Well color': 'Cor do seletor',

        'Easing': 'Suavização',

        'Snap': 'Ajuste à grelha',
        'Type': 'Tipo',

        'Disabled worlds': 'Mundos desativados',
        'Duplicate': 'Duplicar',
        'Export': 'Exportar',
        'Move': 'Mover',

        'Frame': 'Fotograma',
        'Frames': 'Fotogramas',
        'Accent': 'Destaque',
        'Anchor': 'Ponto de ancoragem',
        'Anchors': 'Pontos de ancoragem',

        'Backdrop': 'Fundo',
        'Canvas': 'Área de desenho',
        'Card': 'Cartão',
        'Fixed': 'Fixo',
        'File': 'Ficheiro',
        'Files': 'Ficheiros',
        'Flat': 'Plano',
        'Entries': 'Entradas',
        'Home': 'Início',

        'Floating': 'Flutuante',
        'Cycle': 'Ciclo',
      },
      'ru_RU': <String, String>{
        'Play': 'Воспроизвести',
        'Condition': 'Условие',
        'Block light': 'Свет блока',
        'message player': 'отправить сообщение игроку',
        'run': 'выполнить',

        'Clip': 'Клип',
        'Clips': 'Клипы',
        'Close on death': 'Закрывать при смерти',
        'Close on teleport': 'Закрывать при телепортации',
        'Collision planes': 'Плоскости столкновений',
        'Count': 'Количество',
        'Cull height': 'Высота отсечения',
        'Cull width': 'Ширина отсечения',
        'Culling height': 'Высота отсечения',
        'Culling width': 'Ширина отсечения',

        'Property map': 'Карта свойств',
        'Well color': 'Цвет поля',

        'Easing': 'Кривая анимации',

        'Snap': 'Привязка',
        'Type': 'Тип',

        'Disabled worlds': 'Отключённые миры',
        'Duplicate': 'Дублировать',
        'Export': 'Экспортировать',
        'Move': 'Переместить',

        'Frame': 'Кадр',
        'Frames': 'Кадры',
        'Accent': 'Акцентный цвет',
        'Anchor': 'Точка привязки',
        'Anchors': 'Точки привязки',

        'Card': 'Карточка',
        'Fixed': 'Фиксированный',
        'Arrange': 'Расположить',
        'Flat': 'Плоский',
        'Entries': 'Записи',
        'Home': 'Главная',

        'Floating': 'Плавающий',
        'Cycle': 'Цикл',
      },
      'tr_TR': <String, String>{
        'Play': 'Oynat',
        'Condition': 'Koşul',
        'Block light': 'Blok ışığı',
        'message player': 'oyuncuya mesaj gönder',
        'run': 'çalıştır',

        'Clip': 'Klip',
        'Clips': 'Klipler',
        'Close on death': 'Ölünce kapat',
        'Close on teleport': 'Işınlanınca kapat',
        'Collision planes': 'Çarpışma düzlemleri',
        'Count': 'Sayı',
        'Cull height': 'Kırpma yüksekliği',
        'Cull width': 'Kırpma genişliği',
        'Culling height': 'Kırpma yüksekliği',
        'Culling width': 'Kırpma genişliği',

        'Property map': 'Özellik haritası',
        'Well color': 'Renk alanı',

        'Easing': 'Yumuşatma',

        'Snap': 'Yakalama',
        'Type': 'Tür',

        'Disabled worlds': 'Devre dışı dünyalar',
        'Duplicate': 'Çoğalt',
        'Export': 'Dışa aktar',
        'Move': 'Taşı',

        'Frame': 'Kare',
        'Frames': 'Kareler',
        'Accent': 'Vurgu',
        'Anchor': 'Sabitleme noktası',
        'Anchors': 'Sabitleme noktaları',

        'Canvas': 'Tuval',
        'Card': 'Kart',
        'Fixed': 'Sabit',
        'Flat': 'Düz',
        'Entries': 'Kayıtlar',
        'Home': 'Ana sayfa',

        'Floating': 'Havada',
        'Cycle': 'Döngü',
      },
      'vi_VI': <String, String>{
        'Play': 'Phát',
        'Condition': 'Điều kiện',
        'Block light': 'Ánh sáng khối',
        'message player': 'gửi tin nhắn cho người chơi',
        'run': 'thực thi',

        'Clip': 'Đoạn hoạt ảnh',
        'Clips': 'Các đoạn hoạt ảnh',
        'Close on death': 'Đóng khi chết',
        'Close on teleport': 'Đóng khi dịch chuyển',
        'Collision planes': 'Các mặt phẳng va chạm',
        'Count': 'Số lượng',
        'Cull height': 'Chiều cao vùng hiển thị',
        'Cull width': 'Chiều rộng vùng hiển thị',
        'Culling height': 'Chiều cao vùng hiển thị',
        'Culling width': 'Chiều rộng vùng hiển thị',

        'Property map': 'Bảng thuộc tính',
        'Well color': 'Màu ô chọn',

        'Easing': 'Đường cong chuyển động',

        'Snap': 'Bắt dính',
        'Type': 'Loại',

        'Disabled worlds': 'Các thế giới bị vô hiệu hóa',
        'Duplicate': 'Nhân bản',
        'Export': 'Xuất',
        'Move': 'Di chuyển',

        'Frame': 'Khung hình',
        'Frames': 'Các khung hình',
        'Accent': 'Màu nhấn',
        'Anchor': 'Điểm neo',
        'Anchors': 'Các điểm neo',

        'Canvas': 'Khung vẽ',
        'Card': 'Thẻ',
        'Cell': 'Ô',
        'Components': 'Thành phần',
        'Decoration': 'Trang trí',
        'Element': 'Phần tử',
        'Elements': 'Các phần tử',
        'Entries': 'Các mục',
        'Fixed': 'Cố định',
        'Flat': 'Phẳng',
        'Arrange': 'Sắp xếp',
        'Flow map': 'Sơ đồ luồng',
        'Flow maps': 'Các sơ đồ luồng',
        'Home': 'Trang chủ',

        'Floating': 'Lơ lửng',
        'Cycle': 'Chu kỳ',
      },
      'zh_CN': <String, String>{
        'Play': '播放',
        'Condition': '条件',
        'Block light': '方块光照',
        'message player': '向玩家发送消息',
        'run': '运行',

        'Clip': '动画片段',
        'Clips': '动画片段',
        'Close on death': '死亡时关闭',
        'Close on teleport': '传送时关闭',
        'Collision planes': '碰撞平面',
        'Count': '数量',
        'Cull height': '剔除高度',
        'Cull width': '剔除宽度',
        'Culling height': '剔除高度',
        'Culling width': '剔除宽度',

        'Property map': '属性映射',
        'Well color': '色槽颜色',

        'Easing': '缓动',

        'Snap': '吸附',
        'Type': '类型',

        'Disabled worlds': '已禁用的世界',
        'Duplicate': '复制',
        'Export': '导出',
        'Move': '移动',

        'Frame': '帧',
        'Frames': '帧',
        'Accent': '强调色',
        'Anchor': '锚点',
        'Anchors': '锚点',
        'Canvas': '画布',
        'Card': '卡片',
        'Cell': '单元格',
        'Decoration': '装饰',
        'Entries': '条目',
        'Arrange': '排列',
        'Flat': '平面',
        'Audience': '受众',
        'Home': '主页',

        'Action': '操作',
        'Actions': '操作',

        'Floating': '悬浮',
        'Cycle': '循环',
      },
      'zh_TW': <String, String>{
        'Play': '播放',
        'Condition': '條件',
        'Block light': '方塊光照',
        'message player': '傳送訊息給玩家',
        'run': '執行',

        'Clip': '動畫片段',
        'Clips': '動畫片段',
        'Close on death': '死亡時關閉',
        'Close on teleport': '傳送時關閉',
        'Collision planes': '碰撞平面',
        'Count': '數量',
        'Cull height': '剔除高度',
        'Cull width': '剔除寬度',
        'Culling height': '剔除高度',
        'Culling width': '剔除寬度',

        'Property map': '屬性映射',
        'Well color': '色槽顏色',

        'Easing': '緩動',

        'Snap': '吸附',
        'Type': '類型',

        'Disabled worlds': '已停用的世界',
        'Duplicate': '複製',
        'Export': '匯出',
        'Move': '移動',

        'Frame': '影格',
        'Frames': '影格',
        'Accent': '強調色',
        'Anchor': '錨點',
        'Anchors': '錨點',
        'Canvas': '畫布',
        'Card': '卡片',
        'Cell': '儲存格',
        'Components': '元件',
        'Decoration': '裝飾',
        'Entries': '條目',
        'Arrange': '排列',
        'Flat': '平面',
        'Audience': '目標對象',
        'Home': '首頁',

        'Action': '動作',
        'Actions': '動作',

        'Floating': '懸浮',
        'Cycle': '循環',
      },
    };

const Map<String, Map<String, String>>
_semanticQaGlossary = <String, Map<String, String>>{
  'de_DE': <String, String>{
    'Clear': 'Leeren',
    'Play': 'Abspielen',
    'play': 'abspielen',
    'Condition': 'Bedingung',
    'run': 'ausführen',
    'Run as': 'Ausführen als',
    'Run as player': 'Als Spieler ausführen',

    'Match': 'Abgleich',
    'message player': 'Spieler benachrichtigen',
    'Real drops': 'Echte Drops',
    'Only player drops': 'Nur von Spielern fallen gelassene Gegenstände',
    'Only player-thrown drops': 'Nur von Spielern fallen gelassene Gegenstände',
    'Player drops only': 'Nur von Spielern fallen gelassene Gegenstände',
    'Item icons': 'Gegenstandssymbole',

    'Move the item entity': 'Gegenstandsentität verschieben',

    'Material glob': 'Materialmuster',

    'Track': 'Spur',

    'Gloss Editor': 'Gloss-Editor',
    'Plane normals': 'Ebenennormalen',
    'Ground roll': 'Rollen am Boden',

    'Block light': 'Blocklicht',
    'View range': 'Sichtweite',
    'Native close': 'Natives Schließen',

    'Live fuel': 'Aktueller Brennstoff',

    'Airborne': 'In der Luft',
    'Floating': 'Schwebend',
    'Rolling': 'Rollend',
    'Rebounding': 'Abprallend',
    'Settle': 'Zur Ruhe kommen',
    'Settling': 'Beruhigt sich',
    'Settled': 'Zur Ruhe gekommen',
    'Wake': 'Aufwachen',
    'Hold': 'Halten',
    'Tab lists': 'Tablisten',

    'Tab list in game': 'Tablist im Spiel',

    'Scoreboards': 'Scoreboards',
    'Scoreboard in game': 'Scoreboard im Spiel',
  },
  'es_ES': <String, String>{
    'Play': 'Reproducir',
    'play': 'reproducir',
    'run': 'ejecutar',
    'Run as player': 'Ejecutar como jugador',
    'Match': 'Coincidencia',
    'message player': 'Enviar mensaje al jugador',
    'Real drops': 'Drops reales',
    'Only player drops': 'Solo objetos soltados por jugadores',
    'Only player-thrown drops': 'Solo objetos soltados por jugadores',
    'Player drops only': 'Solo objetos soltados por jugadores',
    'Item icons': 'Iconos de objetos',

    'Move the item entity': 'Mover la entidad de objeto',

    'Material glob': 'Patrón de materiales',

    'Track': 'Pista',

    'Cell': 'Celda',
    'Background': 'Fondo',

    'Gloss Editor': 'Editor de Gloss',
    'Plane normals': 'Normales de los planos',
    'Ground roll': 'Rodadura por el suelo',

    'Block light': 'Luz de bloque',
    'View range': 'Distancia de visualización',
    'Native close': 'Cierre nativo',

    'Live fuel': 'Combustible actual',

    'Airborne': 'En el aire',
    'Floating': 'Flotando',
    'Rolling': 'Rodando',
    'Rebounding': 'Rebotando',
    'Settle': 'Asentarse',
    'Settling': 'Estabilizándose',
    'Settled': 'Estabilizado',
    'Wake': 'Reactivarse',
    'Hold': 'Mantener',
    'Tab lists': 'Tablist',

    'Tab list in game': 'Tablist en el juego',
  },
  'fi_FI': <String, String>{
    'Clear': 'Tyhjennä',
    'Play': 'Toista',
    'play': 'toista',
    'Condition': 'Ehto',
    'run': 'suorita',
    'Run as': 'Suorita käyttäjänä',
    'Run as player': 'Suorita pelaajana',

    'Match': 'Vastaavuus',
    'message player': 'Lähetä viesti pelaajalle',
    'Real drops': 'Aidot pudotukset',
    'Only player drops': 'Vain pelaajien pudottamat esineet',
    'Only player-thrown drops': 'Vain pelaajien pudottamat esineet',
    'Player drops only': 'Vain pelaajien pudottamat esineet',
    'Item icons': 'Esinekuvakkeet',

    'Move the item entity': 'Siirrä esine-entiteettiä',

    'Material glob': 'Materiaalin hakumalli',

    'Tracks': 'Raidat',

    'Gloss Editor': 'Gloss-editori',
    'Plane normals': 'Tasojen normaalit',
    'Ground roll': 'Pyöriminen maassa',
    'Follow yaw': 'Seuraa kiertokulmaa',
    'Follow yaw and pitch': 'Seuraa kierto- ja kallistuskulmaa',

    'Block grid': 'Lohkoruudukko',
    'Block light': 'Lohkovalo',
    'View range': 'Katseluetäisyys',
    'Native close': 'Natiivi sulkeminen',

    'Live fuel': 'Nykyinen polttoaine',

    'Airborne': 'Ilmassa',
    'Floating': 'Kelluva',
    'Rolling': 'Pyörivä',
    'Rebounding': 'Kimpoava',
    'Settle': 'Asettua',
    'Settling': 'Asettumassa',
    'Settled': 'Asettunut',
    'Wake': 'Herätä',
    'Hold': 'Pito',
    'Tab lists': 'Pelaajalistat',

    'Tab list in game': 'Pelaajalista pelissä',
  },
  'fr_FR': <String, String>{
    'Play': 'Lire',
    'play': 'lire',
    'Condition': 'Condition',
    'run': 'exécuter',
    'Run as player': 'Exécuter en tant que joueur',

    'Match': 'Correspondance',
    'Actions': 'Actions',
    'message player': 'Envoyer un message au joueur',
    'Real drops': 'Drops réels',
    'Only player drops': 'Uniquement les objets lâchés par les joueurs',
    'Only player-thrown drops': 'Uniquement les objets lâchés par les joueurs',
    'Player drops only': 'Uniquement les objets lâchés par les joueurs',
    'Item icons': 'Icônes d’objets',

    'Move the item entity': 'Déplacer l’entité d’objet',

    'Material glob': 'Motif de matériaux',

    'Track': 'Piste',

    'Background': 'Arrière-plan',
    'Gloss Editor': 'Éditeur Gloss',
    'Plane normals': 'Normales des plans',
    'Ground roll': 'Roulement au sol',

    'Block light': 'Lumière des blocs',
    'View range': 'Distance d’affichage',
    'Native close': 'Fermeture native',

    'Live fuel': 'Combustible actuel',

    'Airborne': 'En l’air',
    'Floating': 'Flottant',
    'Rolling': 'En roulement',
    'Rebounding': 'En rebond',
    'Settle': 'Se stabiliser',
    'Settling': 'Stabilisation',
    'Settled': 'Stabilisé',
    'Wake': 'Réveil',
    'Hold': 'Maintien',
    'Tab lists': 'Tablists',

    'Tab list in game': 'Tablist en jeu',

    'Scoreboards': 'Scoreboards',
    'Scoreboard in game': 'Scoreboard en jeu',
  },
  'he_IL': <String, String>{
    'Real drops': 'דרופים אמיתיים',
    'Only player drops': 'רק פריטים שהושלכו על ידי שחקנים',
    'Only player-thrown drops': 'רק פריטים שהושלכו על ידי שחקנים',
    'Player drops only': 'רק פריטים שהושלכו על ידי שחקנים',

    'Material glob': 'תבנית חומרים',

    'Gloss Editor': 'עורך Gloss',
    'Plane normals': 'נורמלים למישורים',
    'Ground roll': 'גלגול על הקרקע',
    'Follow yaw': 'עקוב אחר הסבסוב',
    'Random yaw': 'סבסוב אקראי',
    'Random landing yaw': 'סבסוב אקראי בנחיתה',
    'Follow yaw and pitch': 'עקוב אחר סבסוב והטיה',

    'Block grid': 'רשת בלוקים',
    'View range': 'טווח תצוגה',
    'Native close': 'סגירה מובנית',

    'Keyframe': 'פריים מפתח',

    'Live fuel': 'דלק נוכחי',

    'Airborne': 'באוויר',
    'Floating': 'צף',
    'Rolling': 'מתגלגל',
    'Rebounding': 'קופץ חזרה',
    'Settle': 'להתייצב',
    'Settling': 'מתייצב',
    'Settled': 'התייצב',
    'Wake': 'התעוררות',
    'Hold': 'החזקה',
    'Tab lists': 'רשימות שחקנים',

    'Tab list in game': 'רשימת שחקנים במשחק',
  },
  'it_IT': <String, String>{
    'Clear': 'Cancella',
    'Play': 'Riproduci',
    'play': 'riproduci',
    'run': 'esegui',
    'Run as': 'Esegui come',
    'Run as player': 'Esegui come giocatore',
    'Match': 'Corrispondenza',
    'message player': 'Invia un messaggio al giocatore',
    'Real drops': 'Drop reali',
    'Only player drops': 'Solo oggetti lasciati dai giocatori',
    'Only player-thrown drops': 'Solo oggetti lasciati dai giocatori',
    'Player drops only': 'Solo oggetti lasciati dai giocatori',
    'Item icons': 'Icone degli oggetti',

    'Move the item entity': 'Sposta l’entità oggetto',

    'Material glob': 'Pattern materiale',

    'Gloss Editor': 'Editor Gloss',
    'Plane normals': 'Normali dei piani',
    'Ground roll': 'Rotolamento a terra',

    'Block grid': 'Griglia di blocchi',
    'Block light': 'Luce dei blocchi',
    'View range': 'Distanza di visualizzazione',
    'Native close': 'Chiusura nativa',

    'Live fuel': 'Combustibile attuale',

    'Airborne': 'In volo',
    'Floating': 'Galleggiante',
    'Rolling': 'Rotolamento',
    'Rebounding': 'Rimbalzante',
    'Settle': 'Assestarsi',
    'Settling': 'Assestamento',
    'Settled': 'Assestato',
    'Wake': 'Risveglio',
    'Hold': 'Mantieni',
    'Tab lists': 'Tablist',

    'Tab list in game': 'Tablist nel gioco',
  },
  'ja-JP': <String, String>{
    'Real drops': 'リアルドロップ',
    'Only player drops': 'プレイヤーが落としたアイテムのみ',
    'Only player-thrown drops': 'プレイヤーが落としたアイテムのみ',
    'Player drops only': 'プレイヤーが落としたアイテムのみ',
    'Move the item entity': 'アイテムエンティティを移動',

    'Material glob': 'マテリアルパターン',

    'Library': 'ライブラリ',

    'Gloss Editor': 'Gloss エディター',
    'Plane normals': '平面法線',
    'Ground roll': '地面での転がり',

    'Native close': 'ネイティブの閉じる動作',

    'Live fuel': '現在の燃料',

    'Airborne': '空中',
    'Floating': '浮遊',
    'Rolling': '転がり中',
    'Rebounding': '跳ね返り中',
    'Settle': '静止へ移行',
    'Settling': '静止中',
    'Settled': '静止済み',
    'Wake': '再始動',
    'Hold': '保持',
    'Tab lists': 'タブリスト',

    'Tab list in game': 'ゲーム内タブリスト',

    'Scoreboard in game': 'ゲーム内のスコアボード',
  },
  'ko_KR': <String, String>{
    'Real drops': '실제 드롭',
    'Only player drops': '플레이어가 버린 아이템만',
    'Only player-thrown drops': '플레이어가 버린 아이템만',
    'Player drops only': '플레이어가 버린 아이템만',

    'Move the item entity': '아이템 엔티티 이동',

    'Material glob': '재료 패턴',

    'Library': '라이브러리',

    'Gloss Editor': 'Gloss 편집기',

    'Plane normals': '평면 법선',
    'Ground roll': '지면 구르기',

    'Native close': '기본 닫기',

    'Live fuel': '현재 연료',

    'Airborne': '공중',
    'Floating': '떠 있음',
    'Rolling': '구르는 중',
    'Rebounding': '튕기는 중',
    'Settle': '정착 시작',
    'Settling': '정착 중',
    'Settled': '정착됨',
    'Wake': '깨어남',
    'Hold': '유지',
    'Tab lists': '플레이어 목록',

    'Tab list in game': '게임 내 플레이어 목록',
  },
  'lt_LT': <String, String>{
    'Real drops': 'Tikri iškritę daiktai',
    'Only player drops': 'Tik žaidėjų išmesti daiktai',
    'Only player-thrown drops': 'Tik žaidėjų išmesti daiktai',
    'Player drops only': 'Tik žaidėjų išmesti daiktai',
    'Item icons': 'Daiktų piktogramos',

    'Move the item entity': 'Perkelti daikto esybę',

    'Material glob': 'Medžiagų šablonas',

    'Track': 'Takelis',

    'Cell': 'Langelis',
    'Placeholder': 'Vietos žymuo',
    'Keyframe': 'Raktinis kadras',
    'Gloss Editor': 'Gloss redaktorius',
    'Player UUID': 'Žaidėjo UUID',
    'Pixelated player head': 'Pikseliuota žaidėjo galva',
    'Offset from the player': 'Poslinkis nuo žaidėjo',
    'Plane normals': 'Plokštumų normalės',
    'Ground roll': 'Riedėjimas žeme',
    'Follow yaw and pitch': 'Sekti posūkį ir posvyrį',

    'View range': 'Matomumo nuotolis',
    'Native close': 'Integruotas uždarymas',

    'Live fuel': 'Dabartinis kuras',

    'Airborne': 'Ore',
    'Floating': 'Plūduriuojantis',
    'Rolling': 'Riedėjimas',
    'Rebounding': 'Atšokimas',
    'Settle': 'Nusistovėti',
    'Settling': 'Nusistovėjimas',
    'Settled': 'Nusistovėjęs',
    'Wake': 'Pabudimas',
    'Hold': 'Išlaikyti',
    'Tab lists': 'Žaidėjų sąrašai',

    'Tab list in game': 'Žaidėjų sąrašas žaidime',
  },
  'nl_NL': <String, String>{
    'Clear': 'Wissen',
    'Play': 'Afspelen',
    'play': 'afspelen',
    'run': 'uitvoeren',
    'Run as player': 'Uitvoeren als speler',

    'Match': 'Overeenkomst',
    'message player': 'Speler berichten',
    'Real drops': 'Echte drops',
    'Only player drops': 'Alleen door spelers gedropte voorwerpen',
    'Only player-thrown drops': 'Alleen door spelers gedropte voorwerpen',
    'Player drops only': 'Alleen door spelers gedropte voorwerpen',
    'Item icons': 'Voorwerppictogrammen',

    'Move the item entity': 'Voorwerpentiteit verplaatsen',

    'Material glob': 'Materiaalpatroon',

    'Track': 'Spoor',

    'Gloss Editor': 'Gloss-editor',

    'Plane normals': 'Vlaknormalen',
    'Ground roll': 'Rollen over de grond',

    'Block grid': 'Blokkenraster',
    'Block light': 'Bloklicht',
    'View range': 'Weergaveafstand',
    'Native close': 'Ingebouwd sluiten',

    'Live fuel': 'Huidige brandstof',

    'Airborne': 'In de lucht',
    'Floating': 'Zwevend',
    'Rolling': 'Rollend',
    'Rebounding': 'Terugstuitend',
    'Settle': 'Tot rust komen',
    'Settling': 'Komt tot rust',
    'Settled': 'Tot rust gekomen',
    'Wake': 'Ontwaken',
    'Hold': 'Vasthouden',
    'Tab lists': 'Tablists',

    'Tab list in game': 'Tablist in het spel',
  },
  'pl_PL': <String, String>{
    'Real drops': 'Prawdziwe dropy',
    'Only player drops': 'Tylko przedmioty upuszczone przez graczy',
    'Only player-thrown drops': 'Tylko przedmioty upuszczone przez graczy',
    'Player drops only': 'Tylko przedmioty upuszczone przez graczy',
    'Item icons': 'Ikony przedmiotów',

    'Move the item entity': 'Przenieś encję przedmiotu',

    'Material glob': 'Wzorzec materiałów',

    'Track': 'Ścieżka',
    'Tracks': 'Ścieżki',

    'Elements': 'Elementy',
    'Gloss Editor': 'Edytor Gloss',
    'Offset from the player': 'Przesunięcie względem gracza',
    'Plane normals': 'Normalne płaszczyzn',
    'Ground roll': 'Toczenie po ziemi',
    'Follow yaw': 'Podążaj za odchyleniem',
    'Random yaw': 'Losowe odchylenie',

    'Block grid': 'Siatka bloków',
    'View range': 'Zasięg widoczności',
    'Native close': 'Natywne zamykanie',

    'Live fuel': 'Bieżące paliwo',

    'Airborne': 'W powietrzu',
    'Floating': 'Unoszenie się',
    'Rolling': 'Toczenie',
    'Rebounding': 'Odbijanie',
    'Settle': 'Ustabilizowanie',
    'Settling': 'Stabilizowanie',
    'Settled': 'Ustabilizowany',
    'Wake': 'Wybudzenie',
    'Hold': 'Utrzymaj',
    'Tab lists': 'Listy graczy',

    'Tab list in game': 'Lista graczy w grze',
  },
};

const Map<String, Map<String, String>> _alignmentDirectionGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{'Left': 'Links', 'Right': 'Rechts'},
      'es_ES': <String, String>{'Left': 'Izquierda', 'Right': 'Derecha'},
      'fi_FI': <String, String>{'Left': 'Vasen', 'Right': 'Oikea'},
      'fr_FR': <String, String>{'Left': 'Gauche', 'Right': 'Droite'},
      'he_IL': <String, String>{'Left': 'שמאל', 'Right': 'ימין'},
      'it_IT': <String, String>{'Left': 'Sinistra', 'Right': 'Destra'},
      'ja-JP': <String, String>{'Left': '左', 'Right': '右'},
      'ko_KR': <String, String>{'Left': '왼쪽', 'Right': '오른쪽'},
      'lt_LT': <String, String>{'Left': 'Kairė', 'Right': 'Dešinė'},
      'nl_NL': <String, String>{'Left': 'Links', 'Right': 'Rechts'},
      'pl_PL': <String, String>{'Left': 'Lewo', 'Right': 'Prawo'},
      'pt_PT': <String, String>{'Left': 'Esquerda', 'Right': 'Direita'},
      'ru_RU': <String, String>{'Left': 'Влево', 'Right': 'Вправо'},
      'tr_TR': <String, String>{'Left': 'Sol', 'Right': 'Sağ'},
      'vi_VI': <String, String>{'Left': 'Trái', 'Right': 'Phải'},
      'zh_CN': <String, String>{'Left': '左', 'Right': '右'},
      'zh_TW': <String, String>{'Left': '左', 'Right': '右'},
    };

const Map<String, String> _previewDerivedMessageGlossary = <String, String>{
  'Furnace': 'gloss.preview.theme.title.furnace',
  'Hopper': 'gloss.preview.theme.title.hopper',
  'Brewing stand': 'gloss.preview.theme.title.brewing_stand',
  'Beehive': 'gloss.preview.theme.title.beehive',
  'Cauldron': 'gloss.preview.theme.title.cauldron',
  'Chest': 'gloss.preview.theme.title.chest',
  'Dispenser': 'gloss.preview.theme.title.dispenser',
};

const Map<String, String> _lineGlossary = <String, String>{
  'de_DE': 'Zeile',
  'es_ES': 'Línea',
  'fi_FI': 'Rivi',
  'fr_FR': 'Ligne',
  'he_IL': 'שורה',
  'it_IT': 'Riga',
  'ja-JP': '行',
  'ko_KR': '줄',
  'lt_LT': 'Eilutė',
  'nl_NL': 'Regel',
  'pl_PL': 'Wiersz',
  'pt_PT': 'Linha',
  'ru_RU': 'Строка',
  'tr_TR': 'Satır',
  'vi_VI': 'Dòng',
  'zh_CN': '行',
  'zh_TW': '行',
};

const Map<String, String> _enderChestGlossary = <String, String>{
  'de_DE': 'Endertruhe',
  'es_ES': 'Cofre de ender',
  'fi_FI': 'Ender-arkku',
  'fr_FR': "Coffre de l'Ender",
  'he_IL': 'תיבת אנדר',
  'it_IT': 'Baule di ender',
  'ja-JP': 'エンダーチェスト',
  'ko_KR': '엔더 상자',
  'lt_LT': 'Enderio skrynia',
  'nl_NL': 'Enderkist',
  'pl_PL': 'Skrzynia Endu',
  'pt_PT': 'Baú do Ender',
  'ru_RU': 'Эндер-сундук',
  'tr_TR': 'Ender Sandığı',
  'vi_VI': 'Rương Ender',
  'zh_CN': '末影箱',
  'zh_TW': '終界箱',
};

const Map<String, Map<String, String>> _openGlossary =
    <String, Map<String, String>>{
      'de_DE': <String, String>{'action.open': 'Öffnen'},
      'es_ES': <String, String>{'action.open': 'Abrir'},
      'fi_FI': <String, String>{'action.open': 'Avaa'},
      'fr_FR': <String, String>{'action.open': 'Ouvrir'},
      'he_IL': <String, String>{'action.open': 'פתח'},
      'it_IT': <String, String>{'action.open': 'Apri'},
      'ja-JP': <String, String>{'action.open': '開く'},
      'ko_KR': <String, String>{'action.open': '열기'},
      'lt_LT': <String, String>{'action.open': 'Atidaryti'},
      'nl_NL': <String, String>{'action.open': 'Openen'},
      'pl_PL': <String, String>{'action.open': 'Otwórz'},
      'pt_PT': <String, String>{'action.open': 'Abrir'},
      'ru_RU': <String, String>{'action.open': 'Открыть'},
      'tr_TR': <String, String>{'action.open': 'Aç'},
      'vi_VI': <String, String>{'action.open': 'Mở'},
      'zh_CN': <String, String>{'action.open': '打开'},
      'zh_TW': <String, String>{'action.open': '開啟'},
    };

const Map<String, String> _toggleNounGlossary = <String, String>{
  'de_DE': 'Umschalter',
  'es_ES': 'Conmutador',
  'fi_FI': 'Vaihtokytkin',
  'fr_FR': 'Interrupteur',
  'he_IL': 'מתג',
  'it_IT': 'Interruttore',
  'ja-JP': '切り替え',
  'ko_KR': '토글',
  'lt_LT': 'Perjungiklis',
  'nl_NL': 'Schakelaar',
  'pl_PL': 'Przełącznik',
  'pt_PT': 'Interruptor',
  'ru_RU': 'Переключатель',
  'tr_TR': 'Anahtar',
  'vi_VI': 'Nút chuyển',
  'zh_CN': '切换开关',
  'zh_TW': '切換開關',
};
