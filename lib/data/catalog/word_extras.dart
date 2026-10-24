import '../models/word_sense.dart';

class WordExtraData {
  final List<String> synonyms;
  final List<WordSense> senses;
  final String? grammarNote;
  final String? usageNote;

  const WordExtraData({
    this.synonyms = const [],
    this.senses = const [],
    this.grammarNote,
    this.usageNote,
  });
}

/// Extra learning fields kept in app code so SQLite/Supabase schemas stay unchanged.
const wordExtrasById = <String, WordExtraData>{
  'b1_achieve': WordExtraData(
    synonyms: ['accomplish', 'attain'],
    grammarNote:
        'Transitive verb: achieve + noun. “Achieve a goal / result / success.”',
  ),
  'pv_get_up': WordExtraData(
    grammarNote: 'Intransitive. “I get up at 7.” Not used with an object.',
    usageNote: 'Günlük rutinde uyanıp yataktan kalkmak için kullanılır.',
  ),
  'pv_give_up': WordExtraData(
    senses: [
      WordSense(
        meaningTr: 'vazgeçmek; bırakmak',
        exampleEn: 'She gave up smoking last year.',
        exampleTr: 'Geçen yıl sigarayı bıraktı.',
        note: 'Alışkanlık veya girişimden vazgeçmek.',
      ),
      WordSense(
        meaningTr: 'teslim etmek; elinden bırakmak',
        exampleEn: 'He gave up his seat to an older passenger.',
        exampleTr: 'Yerini yaşlı bir yolcuya verdi.',
      ),
    ],
    grammarNote: 'give up + noun / give up + -ing: give up chocolate, give up trying.',
  ),
  'pv_find_out': WordExtraData(
    grammarNote: 'find out + clause / about + noun: find out what happened.',
    usageNote: 'Bilgiyi keşfetmek veya öğrenmek; “find” tek başına “bulmak”tır.',
  ),
  'pv_look_forward_to': WordExtraData(
    grammarNote: 'look forward to + noun / -ing. “to” bir preposition’dır: looking forward to seeing you.',
  ),
  'id_break_the_ice': WordExtraData(
    usageNote:
        'İlk tanışmada sohbeti başlatmak, ortamı yumuşatmak. Kelime kelime “buz kırmak” değil.',
    grammarNote: 'Often: break the ice with a joke / question.',
  ),
  'pv_go_ahead': WordExtraData(
    senses: [
      WordSense(
        meaningTr: 'devam et; buyur; oturabilirsin',
        exampleEn: 'No, go ahead. The seat is free.',
        exampleTr: 'Hayır, buyur. Yer boş.',
        note: 'Bu bağlamda izin vermek: sandalyeye oturabilirsin. “Vazgeçmek” anlamına gelmez.',
      ),
    ],
    usageNote:
        '“Go ahead” günlük konuşmada “devam et / buyur” demektir; örneğin boş koltuğa oturma izni.',
    grammarNote: 'Often used alone as a short reply: “Go ahead.”',
  ),
  'col_make_a_decision': WordExtraData(
    grammarNote: 'Collocation: make (not do) a decision. Also: take a decision (UK).',
  ),
  'col_heavy_rain': WordExtraData(
    usageNote: '“Strong rain” denmez; doğal eşleşme “heavy rain”dir.',
  ),
};
