import 'dart:async';
import 'dart:convert';
import 'dart:io';

class DialogueTextToken {
  const DialogueTextToken({
    required this.raw,
    required this.leading,
    required this.core,
    required this.trailing,
    required this.isWord,
  });

  final String raw;
  final String leading;
  final String core;
  final String trailing;
  final bool isWord;
}

class DialogueWordMeaning {
  const DialogueWordMeaning({
    required this.word,
    required this.meaningTr,
    this.partOfSpeech,
    this.pronunciation,
    this.level,
    this.wordId,
    this.fromCatalog = false,
  });

  final String word;
  final String meaningTr;
  final String? partOfSpeech;
  final String? pronunciation;
  final String? level;
  final String? wordId;
  final bool fromCatalog;
}

final _tokenSplitRegex = RegExp(r'\S+|\s+');
final _wordPartsRegex = RegExp(r'^([^A-Za-z0-9]*)(.*?)([^A-Za-z0-9]*)$');
final _hasLetterOrDigit = RegExp(r'[A-Za-z0-9]');

/// Splits dialogue text into tokens while preserving whitespace and punctuation
/// so `tokens.map((t) => t.raw).join() == text`.
List<DialogueTextToken> tokenizeDialogueText(String text) {
  final tokens = <DialogueTextToken>[];
  for (final match in _tokenSplitRegex.allMatches(text)) {
    final raw = match.group(0)!;
    if (raw.trim().isEmpty || !_hasLetterOrDigit.hasMatch(raw)) {
      tokens.add(DialogueTextToken(
        raw: raw,
        leading: raw,
        core: '',
        trailing: '',
        isWord: false,
      ));
      continue;
    }
    final parts = _wordPartsRegex.firstMatch(raw);
    final leading = parts?.group(1) ?? '';
    final core = parts?.group(2) ?? raw;
    final trailing = parts?.group(3) ?? '';
    tokens.add(DialogueTextToken(
      raw: raw,
      leading: leading,
      core: core,
      trailing: trailing,
      isWord: core.isNotEmpty && _hasLetterOrDigit.hasMatch(core),
    ));
  }
  return tokens;
}

String normalizeLookupWord(String word) =>
    word.trim().toLowerCase().replaceAll('’', "'");

/// Generates candidate dictionary base forms for an inflected English word.
List<String> candidateWordForms(String rawWord) {
  final w = normalizeLookupWord(rawWord);
  if (w.isEmpty) return const [];
  final out = <String>{w};

  final irregular = _irregularBases[w];
  if (irregular != null) out.add(irregular);

  if (w.endsWith("'s") && w.length > 2) {
    out.add(w.substring(0, w.length - 2));
  }

  if (w.endsWith('ies') && w.length > 4) {
    out.add('${w.substring(0, w.length - 3)}y');
  }
  if (w.endsWith('ves') && w.length > 4) {
    out.add('${w.substring(0, w.length - 3)}f');
    out.add('${w.substring(0, w.length - 3)}fe');
  }
  if (w.endsWith('es') && w.length > 3) {
    out.add(w.substring(0, w.length - 2));
  }
  if (w.endsWith('s') && !w.endsWith('ss') && w.length > 2) {
    out.add(w.substring(0, w.length - 1));
  }

  if (w.endsWith('ied') && w.length > 4) {
    out.add('${w.substring(0, w.length - 3)}y');
  }
  if (w.endsWith('ed') && w.length > 3) {
    final stem = w.substring(0, w.length - 2);
    out.add(stem);
    out.add(w.substring(0, w.length - 1)); // e.g. reserved -> reserve
    if (stem.length >= 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
      out.add(stem.substring(0, stem.length - 1)); // stopped -> stop
    }
  }

  if (w.endsWith('ing') && w.length > 4) {
    final stem = w.substring(0, w.length - 3);
    out.add(stem);
    out.add('${stem}e'); // making -> make
    if (stem.length >= 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
      out.add(stem.substring(0, stem.length - 1)); // sitting -> sit
    }
  }

  if (w.endsWith('ily') && w.length > 4) {
    out.add('${w.substring(0, w.length - 3)}y');
  }
  if (w.endsWith('ly') && w.length > 3) {
    out.add(w.substring(0, w.length - 2));
  }
  if (w.endsWith('er') && w.length > 3) {
    final stem = w.substring(0, w.length - 2);
    out.add(stem);
    out.add('${stem}e');
  }
  if (w.endsWith('est') && w.length > 4) {
    final stem = w.substring(0, w.length - 3);
    out.add(stem);
    out.add('${stem}e');
  }

  return out.toList(growable: false);
}

DialogueWordMeaning? lookupCoreDialogueWord(String rawWord) {
  for (final candidate in candidateWordForms(rawWord)) {
    final entry = _coreGlossary[candidate];
    if (entry != null) {
      return DialogueWordMeaning(
        word: rawWord,
        meaningTr: entry.$1,
        partOfSpeech: entry.$2,
      );
    }
  }
  return null;
}

final Map<String, String?> _onlineTranslationCache = {};

/// Lightweight fallback translation for words absent from the local/remote
/// catalog and core glossary. Fails quietly offline or in tests.
Future<String?> fetchOnlineWordTranslation(String rawWord) async {
  final normalized = normalizeLookupWord(rawWord);
  if (normalized.isEmpty) return null;
  if (_onlineTranslationCache.containsKey(normalized)) {
    return _onlineTranslationCache[normalized];
  }

  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 2);
  try {
    final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
      'client': 'gtx',
      'sl': 'en',
      'tl': 'tr',
      'dt': 't',
      'q': normalized,
    });
    final request = await client.getUrl(uri).timeout(
          const Duration(seconds: 2),
        );
    final response = await request.close().timeout(
          const Duration(seconds: 2),
        );
    if (response.statusCode != 200) return null;
    final body = await response.transform(utf8.decoder).join().timeout(
          const Duration(seconds: 2),
        );
    final decoded = jsonDecode(body);
    if (decoded is List &&
        decoded.isNotEmpty &&
        decoded[0] is List &&
        (decoded[0] as List).isNotEmpty) {
      final first = (decoded[0] as List).first;
      if (first is List && first.isNotEmpty && first[0] is String) {
        final translated = (first[0] as String).trim();
        if (translated.isNotEmpty &&
            translated.toLowerCase() != normalized.toLowerCase()) {
          _onlineTranslationCache[normalized] = translated;
          return translated;
        }
      }
    }
  } catch (_) {
    // Offline or blocked; fall back gracefully without caching failure.
  } finally {
    client.close(force: true);
  }
  return null;
}

const Map<String, String> _irregularBases = {
  'am': 'be',
  'is': 'be',
  'are': 'be',
  'was': 'be',
  'were': 'be',
  'been': 'be',
  'being': 'be',
  'has': 'have',
  'had': 'have',
  'does': 'do',
  'did': 'do',
  'done': 'do',
  'went': 'go',
  'gone': 'go',
  'taken': 'take',
  'took': 'take',
  'saw': 'see',
  'seen': 'see',
  'made': 'make',
  'said': 'say',
  'got': 'get',
  'gotten': 'get',
  'bought': 'buy',
  'brought': 'bring',
  'thought': 'think',
  'found': 'find',
  'gave': 'give',
  'given': 'give',
  'told': 'tell',
  'felt': 'feel',
  'left': 'leave',
  'paid': 'pay',
  'met': 'meet',
  'sat': 'sit',
  'stood': 'stand',
  'heard': 'hear',
  'kept': 'keep',
  'held': 'hold',
  'wrote': 'write',
  'written': 'write',
  'spoke': 'speak',
  'spoken': 'speak',
  'chose': 'choose',
  'chosen': 'choose',
  'wore': 'wear',
  'worn': 'wear',
  'ate': 'eat',
  'eaten': 'eat',
  'drank': 'drink',
  'drunk': 'drink',
  'came': 'come',
  'knew': 'know',
  'known': 'know',
  'began': 'begin',
  'begun': 'begin',
  'ran': 'run',
  'sent': 'send',
  'spent': 'spend',
  'lost': 'lose',
  'won': 'win',
  'slept': 'sleep',
  'understood': 'understand',
  'better': 'good',
  'best': 'good',
  'worse': 'bad',
  'worst': 'bad',
  'more': 'much',
  'most': 'much',
  'less': 'little',
  'least': 'little',
};

const Map<String, (String, String)> _coreGlossary = {
  // Contractions & pronouns
  "i'm": ('ben ...-im', 'kısaltma'),
  "you're": ('sen ...-sin / siz ...-siniz', 'kısaltma'),
  "he's": ('o ... (erkek)', 'kısaltma'),
  "she's": ('o ... (kadın)', 'kısaltma'),
  "it's": ('bu / o ...', 'kısaltma'),
  "we're": ('biz ...-iz', 'kısaltma'),
  "they're": ('onlar ...', 'kısaltma'),
  "i'd": ('isterdim / -ardım', 'kısaltma'),
  "you'd": ('isterdin / -ardın', 'kısaltma'),
  "i'll": ('-acağım / -eceğim', 'kısaltma'),
  "you'll": ('-acaksın / -eceksin', 'kısaltma'),
  "we'll": ('-acağız / -eceğiz', 'kısaltma'),
  "i've": ('sahibim / -mişim', 'kısaltma'),
  "you've": ('sahipsin / -mişsin', 'kısaltma'),
  "what's": ('nedir / ne', 'kısaltma'),
  "that's": ('bu / şu ...', 'kısaltma'),
  "there's": ('... var', 'kısaltma'),
  "here's": ('işte burada', 'kısaltma'),
  "don't": ('yapma / ...-miyor', 'kısaltma'),
  "doesn't": ('...-miyor / ...-maz', 'kısaltma'),
  "didn't": ('...-medi / ...-madı', 'kısaltma'),
  "can't": ('yapamam / -emez', 'kısaltma'),
  'cannot': ('yapamamak / -ememek', 'fiil'),
  "couldn't": ('yapamadı / -emedi', 'kısaltma'),
  "won't": ('yapmayacak / -meyecek', 'kısaltma'),
  "wouldn't": ('yapmazdı', 'kısaltma'),
  "isn't": ('değil', 'kısaltma'),
  "aren't": ('değil / değiller', 'kısaltma'),
  "wasn't": ('değildi', 'kısaltma'),
  "weren't": ('değillerdi', 'kısaltma'),
  "haven't": ('yok / ...-medim', 'kısaltma'),
  "hasn't": ('yok / ...-medi', 'kısaltma'),
  "let's": ('hadi ...-elim', 'kısaltma'),
  'i': ('ben', 'zamir'),
  'you': ('sen; siz', 'zamir'),
  'he': ('o (erkek)', 'zamir'),
  'she': ('o (kadın)', 'zamir'),
  'it': ('o (cansız/hayvan)', 'zamir'),
  'we': ('biz', 'zamir'),
  'they': ('onlar', 'zamir'),
  'me': ('beni; bana', 'zamir'),
  'him': ('onu; ona (erkek)', 'zamir'),
  'her': ('onu; onun (kadın)', 'zamir'),
  'us': ('bizi; bize', 'zamir'),
  'them': ('onları; onlara', 'zamir'),
  'my': ('benim', 'iyelik'),
  'your': ('senin; sizin', 'iyelik'),
  'his': ('onun (erkek)', 'iyelik'),
  'its': ('onun', 'iyelik'),
  'our': ('bizim', 'iyelik'),
  'their': ('onların', 'iyelik'),
  'mine': ('benimki', 'zamir'),
  'yours': ('seninki; sizinki', 'zamir'),
  'this': ('bu', 'işaret'),
  'that': ('şu; o', 'işaret'),
  'these': ('bunlar', 'işaret'),
  'those': ('şunlar; onlar', 'işaret'),
  'someone': ('biri; birisi', 'zamir'),
  'anyone': ('herhangi biri', 'zamir'),
  'everyone': ('herkes', 'zamir'),
  'no one': ('hiç kimse', 'zamir'),
  'something': ('bir şey', 'zamir'),
  'anything': ('herhangi bir şey', 'zamir'),
  'everything': ('her şey', 'zamir'),
  'nothing': ('hiçbir şey', 'zamir'),

  // Articles, conjunctions, prepositions
  'a': ('bir', 'belirteç'),
  'an': ('bir', 'belirteç'),
  'the': ('belirli (o / bu)', 'belirteç'),
  'and': ('ve', 'bağlaç'),
  'or': ('veya; ya da', 'bağlaç'),
  'but': ('ama; fakat', 'bağlaç'),
  'so': ('bu yüzden; öyleyse', 'bağlaç'),
  'if': ('eğer', 'bağlaç'),
  'because': ('çünkü', 'bağlaç'),
  'while': ('-iken', 'bağlaç'),
  'when': ('ne zaman; -dığında', 'bağlaç'),
  'where': ('nerede; nereye', 'soru'),
  'what': ('ne', 'soru'),
  'which': ('hangi', 'soru'),
  'who': ('kim', 'soru'),
  'whose': ('kimin', 'soru'),
  'why': ('neden; niçin', 'soru'),
  'how': ('nasıl', 'soru'),
  'in': ('içinde; -de/-da', 'edat'),
  'on': ('üstünde; -de/-da', 'edat'),
  'at': ('-de/-da; yanında', 'edat'),
  'to': ('-e/-a; -mek için', 'edat'),
  'for': ('için', 'edat'),
  'of': ('-in/-ın', 'edat'),
  'with': ('ile; birlikte', 'edat'),
  'without': ('-sız / olmadan', 'edat'),
  'from': ('-den/-dan', 'edat'),
  'by': ('tarafından; ile', 'edat'),
  'about': ('hakkında; yaklaşık', 'edat'),
  'as': ('olarak; gibi', 'edat'),
  'into': ('içine', 'edat'),
  'through': ('boyunca; içinden', 'edat'),
  'during': ('sırasında', 'edat'),
  'before': ('önce', 'edat'),
  'after': ('sonra', 'edat'),
  'between': ('arasında', 'edat'),
  'under': ('altında', 'edat'),
  'over': ('üzerinde; orada', 'edat'),
  'above': ('yukarısında', 'edat'),
  'below': ('aşağısında', 'edat'),
  'near': ('yakınında', 'edat'),
  'next': ('sonraki; bitişik', 'sıfat'),

  // Auxiliaries & modals
  'be': ('olmak', 'fiil'),
  'have': ('sahip olmak', 'fiil'),
  'do': ('yapmak', 'fiil'),
  'can': ('-ebilmek; yapabilmek', 'yardımcı fiil'),
  'could': ('-ebilirdi; rica ederim', 'yardımcı fiil'),
  'will': ('-ecek / -acak', 'yardımcı fiil'),
  'would': ('isterdi; -ardı/-erdi', 'yardımcı fiil'),
  'should': ('-meli / -malı', 'yardımcı fiil'),
  'may': ('-ebilir; izin', 'yardımcı fiil'),
  'might': ('belki ...-ebilir', 'yardımcı fiil'),
  'must': ('zorunda olmak', 'yardımcı fiil'),

  // Common dialogue words
  'hi': ('merhaba; selam', 'ünlem'),
  'hello': ('merhaba', 'ünlem'),
  'hey': ('selam; hey', 'ünlem'),
  'goodbye': ('hoşça kal', 'ünlem'),
  'bye': ('hoşça kal', 'ünlem'),
  'please': ('lütfen', 'zarf'),
  'thank': ('teşekkür etmek', 'fiil'),
  'thanks': ('teşekkürler', 'ünlem'),
  'sorry': ('üzgünüm; affedersiniz', 'sıfat'),
  'excuse': ('affetmek; mazur görmek', 'fiil'),
  'welcome': ('hoş geldiniz; rica ederim', 'ünlem'),
  'yes': ('evet', 'zarf'),
  'no': ('hayır; yok', 'zarf'),
  'not': ('değil', 'zarf'),
  'maybe': ('belki', 'zarf'),
  'sure': ('tabii; emin', 'sıfat'),
  'okay': ('tamam', 'ünlem'),
  'ok': ('tamam', 'ünlem'),
  'course': ('elbette (of course); kurs', 'isim'),
  'fine': ('iyi; güzel', 'sıfat'),
  'well': ('iyi; şey...', 'zarf'),
  'great': ('harika; çok iyi', 'sıfat'),
  'good': ('iyi', 'sıfat'),
  'nice': ('hoş; güzel', 'sıfat'),
  'bad': ('kötü', 'sıfat'),
  'new': ('yeni', 'sıfat'),
  'old': ('eski; yaşlı', 'sıfat'),
  'small': ('küçük', 'sıfat'),
  'big': ('büyük', 'sıfat'),
  'large': ('geniş; büyük', 'sıfat'),
  'medium': ('orta boy', 'sıfat'),
  'long': ('uzun', 'sıfat'),
  'short': ('kısa', 'sıfat'),
  'hot': ('sıcak', 'sıfat'),
  'cold': ('soğuk', 'sıfat'),
  'ready': ('hazır', 'sıfat'),
  'free': ('boş; ücretsiz', 'sıfat'),
  'busy': ('meşgul', 'sıfat'),
  'open': ('açık; açmak', 'sıfat'),
  'closed': ('kapalı', 'sıfat'),
  'right': ('doğru; sağ', 'sıfat'),
  'left': ('sol; ayrıldı', 'sıfat'),
  'first': ('ilk; birinci', 'sıfat'),
  'last': ('son; geçen', 'sıfat'),
  'same': ('aynı', 'sıfat'),
  'different': ('farklı', 'sıfat'),
  'other': ('diğer', 'sıfat'),
  'another': ('bir başka', 'sıfat'),
  'just': ('sadece; az önce', 'zarf'),
  'only': ('sadece; yalnızca', 'zarf'),
  'very': ('çok', 'zarf'),
  'really': ('gerçekten', 'zarf'),
  'too': ('da/de; aşırı', 'zarf'),
  'also': ('ayrıca', 'zarf'),
  'here': ('burada; buraya', 'zarf'),
  'there': ('orada; oraya', 'zarf'),
  'now': ('şimdi', 'zarf'),
  'then': ('sonra; o zaman', 'zarf'),
  'soon': ('yakında; kısa sürede', 'zarf'),
  'today': ('bugün', 'zarf'),
  'tomorrow': ('yarın', 'zarf'),
  'yesterday': ('dün', 'zarf'),
  'always': ('her zaman', 'zarf'),
  'never': ('asla', 'zarf'),
  'often': ('sık sık', 'zarf'),
  'sometimes': ('bazen', 'zarf'),
  'again': ('tekrar; yeniden', 'zarf'),
  'still': ('hâlâ; gazsız (su)', 'zarf / sıfat'),
  'sparkling': ('gazlı; maden suyu', 'sıfat'),
  'much': ('çok (miktar)', 'zarf'),
  'many': ('çok (sayı)', 'sıfat'),
  'some': ('biraz; bazı', 'belirteç'),
  'any': ('herhangi; hiç', 'belirteç'),
  'all': ('hepsi; tüm', 'belirteç'),
  'every': ('her', 'belirteç'),

  // Everyday nouns & verbs in dialogues
  'seat': ('koltuk; yer', 'isim'),
  'take': ('almak; dolu olmak (taken)', 'fiil'),
  'ahead': ('ileri; önde (go ahead: buyur)', 'zarf'),
  'go': ('gitmek', 'fiil'),
  'come': ('gelmek', 'fiil'),
  'wait': ('beklemek', 'fiil'),
  'sit': ('oturmak', 'fiil'),
  'down': ('aşağı; oturmak (sit down)', 'zarf'),
  'up': ('yukarı', 'zarf'),
  'read': ('okumak', 'fiil'),
  'order': ('sipariş vermek; sipariş', 'fiil / isim'),
  'like': ('istemek (would like); sevmek; gibi', 'fiil / edat'),
  'want': ('istemek', 'fiil'),
  'need': ('ihtiyaç duymak', 'fiil'),
  'get': ('almak; elde etmek', 'fiil'),
  'give': ('vermek', 'fiil'),
  'make': ('yapmak', 'fiil'),
  'know': ('bilmek; tanımak', 'fiil'),
  'think': ('düşünmek', 'fiil'),
  'see': ('görmek', 'fiil'),
  'look': ('bakmak; görünmek', 'fiil'),
  'find': ('bulmak', 'fiil'),
  'say': ('söylemek', 'fiil'),
  'tell': ('anlatmak; söylemek', 'fiil'),
  'ask': ('sormak; istemek', 'fiil'),
  'help': ('yardım etmek; yardım', 'fiil / isim'),
  'try': ('denemek', 'fiil'),
  'check': ('kontrol etmek; hesap', 'fiil / isim'),
  'let': ('izin vermek; bırakmak', 'fiil'),
  'meet': ('tanışmak; buluşmak', 'fiil'),
  'start': ('başlamak', 'fiil'),
  'work': ('çalışmak; iş', 'fiil / isim'),
  'live': ('yaşamak', 'fiil'),
  'buy': ('satın almak', 'fiil'),
  'pay': ('ödemek', 'fiil'),
  'eat': ('yemek yemek', 'fiil'),
  'drink': ('içmek', 'fiil'),
  'feel': ('hissetmek', 'fiil'),
  'leave': ('ayrılmak; bırakmak', 'fiil'),
  'bring': ('getirmek', 'fiil'),
  'keep': ('tutmak; saklamak', 'fiil'),
  'call': ('aramak; çağırmak', 'fiil'),
  'use': ('kullanmak', 'fiil'),
  'show': ('göstermek', 'fiil'),
  'understand': ('anlamak', 'fiil'),
  'speak': ('konuşmak', 'fiil'),
  'talk': ('konuşmak', 'fiil'),
  'listen': ('dinlemek', 'fiil'),
  'learn': ('öğrenmek', 'fiil'),
  'study': ('çalışmak; ders çalışmak', 'fiil'),
  'write': ('yazmak', 'fiil'),
  'choice': ('seçim; tercih', 'isim'),
  'chicken': ('tavuk', 'isim'),
  'water': ('su', 'isim'),
  'coffee': ('kahve', 'isim'),
  'tea': ('çay', 'isim'),
  'soup': ('çorba', 'isim'),
  'food': ('yemek; yiyecek', 'isim'),
  'menu': ('menü', 'isim'),
  'table': ('masa', 'isim'),
  'bill': ('hesap; fatura', 'isim'),
  'price': ('fiyat', 'isim'),
  'money': ('para', 'isim'),
  'shirt': ('gömlek', 'isim'),
  'fitting': ('deneme (fitting room: kabin)', 'sıfat'),
  'room': ('oda; kabin', 'isim'),
  'size': ('beden; boyut', 'isim'),
  'color': ('renk', 'isim'),
  'time': ('zaman; saat', 'isim'),
  'day': ('gün', 'isim'),
  'week': ('hafta', 'isim'),
  'month': ('ay', 'isim'),
  'year': ('yıl', 'isim'),
  'morning': ('sabah', 'isim'),
  'afternoon': ('öğleden sonra', 'isim'),
  'evening': ('akşam', 'isim'),
  'night': ('gece', 'isim'),
  'lunch': ('öğle yemeği', 'isim'),
  'breakfast': ('kahvaltı', 'isim'),
  'dinner': ('akşam yemeği', 'isim'),
  'name': ('isim; ad', 'isim'),
  'class': ('sınıf; ders', 'isim'),
  'english': ('İngilizce', 'isim'),
  'teacher': ('öğretmen', 'isim'),
  'student': ('öğrenci', 'isim'),
  'friend': ('arkadaş', 'isim'),
  'photo': ('fotoğraf', 'isim'),
  'dog': ('köpek', 'isim'),
  'cat': ('kedi', 'isim'),
  'home': ('ev; yuva', 'isim'),
  'house': ('ev', 'isim'),
  'place': ('yer; mekan', 'isim'),
  'way': ('yol; yöntem', 'isim'),
  'thing': ('şey', 'isim'),
  'person': ('kişi', 'isim'),
  'people': ('insanlar', 'isim'),
  'mr': ('Bay', 'hitap'),
  'mrs': ('Bayan', 'hitap'),
  'ms': ('Bayan', 'hitap'),
  'one': ('bir', 'sayı'),
  'two': ('iki', 'sayı'),
  'three': ('üç', 'sayı'),
  'four': ('dört', 'sayı'),
  'five': ('beş', 'sayı'),
  'six': ('altı', 'sayı'),
  'seven': ('yedi', 'sayı'),
  'eight': ('sekiz', 'sayı'),
  'nine': ('dokuz', 'sayı'),
  'ten': ('on', 'sayı'),
};
