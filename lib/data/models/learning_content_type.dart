enum LearningContentType {
  vocabulary,
  phrasalVerb,
  idiom,
  collocation,
  dialogue,
}

extension LearningContentTypeX on LearningContentType {
  String get id => switch (this) {
        LearningContentType.vocabulary => 'vocabulary',
        LearningContentType.phrasalVerb => 'phrasal_verb',
        LearningContentType.idiom => 'idiom',
        LearningContentType.collocation => 'collocation',
        LearningContentType.dialogue => 'dialogue',
      };

  String get label => switch (this) {
        LearningContentType.vocabulary => 'Kelimeler',
        LearningContentType.phrasalVerb => 'Phrasal Verbs',
        LearningContentType.idiom => 'Deyimler',
        LearningContentType.collocation => 'Kelime Grubu',
        LearningContentType.dialogue => 'Diyaloglar',
      };

  String get shortLabel => switch (this) {
        LearningContentType.vocabulary => 'Kelime',
        LearningContentType.phrasalVerb => 'Phrasal Verb',
        LearningContentType.idiom => 'Deyim',
        LearningContentType.collocation => 'Kelime Grubu',
        LearningContentType.dialogue => 'Diyalog',
      };

  String? get categoryId => switch (this) {
        LearningContentType.phrasalVerb => 'phrasal_verbs',
        LearningContentType.idiom => 'idioms',
        LearningContentType.collocation => 'collocations',
        _ => null,
      };

  static LearningContentType fromCategoryId(String? categoryId) {
    return switch (categoryId) {
      'phrasal_verbs' => LearningContentType.phrasalVerb,
      'idioms' => LearningContentType.idiom,
      'collocations' => LearningContentType.collocation,
      _ => LearningContentType.vocabulary,
    };
  }

  static LearningContentType? fromFilterId(String? id) {
    return switch (id) {
      'vocabulary' => LearningContentType.vocabulary,
      'phrasal_verb' => LearningContentType.phrasalVerb,
      // Idioms were removed from the app; old links open the default screen.
      'collocation' => LearningContentType.collocation,
      'dialogue' => LearningContentType.dialogue,
      _ => null,
    };
  }
}
