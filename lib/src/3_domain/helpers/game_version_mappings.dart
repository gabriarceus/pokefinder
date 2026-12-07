/// Maps between individual game versions and PokeAPI version groups.
class GameVersionMappings {
  const GameVersionMappings._();

  /// PokeAPI version groups and their versions, in release order.
  static const Map<String, List<String>> _groupToVersions = {
    'red-green-japan': ['red-japan', 'green-japan'],
    'blue-japan': ['blue-japan'],
    'red-blue': ['red', 'blue'],
    'yellow': ['yellow'],
    'gold-silver': ['gold', 'silver'],
    'crystal': ['crystal'],
    'ruby-sapphire': ['ruby', 'sapphire'],
    'emerald': ['emerald'],
    'colosseum': ['colosseum'],
    'xd': ['xd'],
    'firered-leafgreen': ['firered', 'leafgreen'],
    'diamond-pearl': ['diamond', 'pearl'],
    'platinum': ['platinum'],
    'heartgold-soulsilver': ['heartgold', 'soulsilver'],
    'black-white': ['black', 'white'],
    'black-2-white-2': ['black-2', 'white-2'],
    'x-y': ['x', 'y'],
    'omega-ruby-alpha-sapphire': ['omega-ruby', 'alpha-sapphire'],
    'sun-moon': ['sun', 'moon'],
    'ultra-sun-ultra-moon': ['ultra-sun', 'ultra-moon'],
    'lets-go-pikachu-lets-go-eevee': ['lets-go-pikachu', 'lets-go-eevee'],
    'sword-shield': ['sword', 'shield'],
    'the-isle-of-armor': [
      'the-isle-of-armor-sword',
      'the-isle-of-armor-shield',
    ],
    'the-crown-tundra': ['the-crown-tundra-sword', 'the-crown-tundra-shield'],
    'brilliant-diamond-shining-pearl': ['brilliant-diamond', 'shining-pearl'],
    'legends-arceus': ['legends-arceus'],
    'scarlet-violet': ['scarlet', 'violet'],
    'the-teal-mask': ['the-teal-mask-scarlet', 'the-teal-mask-violet'],
    'the-indigo-disk': ['the-indigo-disk-scarlet', 'the-indigo-disk-violet'],
    'legends-za': ['legends-za'],
    'mega-dimension': ['mega-dimension'],
    'champions': ['champions'],
  };

  static final Map<String, String> _versionToGroup = () {
    final map = <String, String>{};
    for (final entry in _groupToVersions.entries) {
      for (final v in entry.value) {
        map[v] = entry.key;
      }
    }
    return map;
  }();

  /// Canonical chronological list of game versions across generations.
  static final List<String> canonicalVersions = List<String>.unmodifiable([
    for (final versions in _groupToVersions.values) ...versions,
  ]);

  /// O(1) release rank of every canonical version.
  static final Map<String, int> _versionRanks = {
    for (var i = 0; i < canonicalVersions.length; i++) canonicalVersions[i]: i,
  };

  /// O(1) release rank of every version group.
  static final Map<String, int> _groupRanks = _buildGroupRanks();

  static Map<String, int> _buildGroupRanks() {
    final ranks = <String, int>{};
    var index = 0;
    for (final group in _groupToVersions.keys) {
      ranks[group] = index++;
    }
    return ranks;
  }

  /// Sorts [versions] in-place according to chronological franchise release order,
  /// with unrecognized versions sorted alphabetically at the end.
  static void sortVersions(List<String> versions) {
    versions.sort((a, b) {
      final indexA = _versionRanks[a.toLowerCase()] ?? -1;
      final indexB = _versionRanks[b.toLowerCase()] ?? -1;
      if (indexA != -1 && indexB != -1) {
        return indexA.compareTo(indexB);
      }
      if (indexA != -1) return -1;
      if (indexB != -1) return 1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
  }

  /// Returns the most recent group in [versionGroups] by release order, or
  /// null when none is known.
  static String? latestVersionGroup(Iterable<String> versionGroups) {
    String? latest;
    var latestIndex = -1;
    for (final group in versionGroups) {
      final index = _groupRanks[group.toLowerCase()] ?? -1;
      if (index > latestIndex) {
        latest = group;
        latestIndex = index;
      }
    }
    return latest;
  }

  /// Resolves the version group for a specific [version].
  /// Returns [version] itself if no explicit mapping is known.
  static String versionGroupFor(String version) =>
      _versionToGroup[version.toLowerCase()] ?? version;

  /// Returns the list of versions contained within [versionGroup].
  static List<String> versionsForGroup(String versionGroup) =>
      _groupToVersions[versionGroup.toLowerCase()] ?? [versionGroup];
}
