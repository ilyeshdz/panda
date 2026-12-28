import 'dart:math' as math;

import 'memory_item.dart';

/// Privacy guard preventing models from silently storing secrets/credentials.
class MemoryPrivacyGuard {
  const MemoryPrivacyGuard._();

  static final List<RegExp> _sensitivePatterns = [
    RegExp(r'\b(sk-[a-zA-Z0-9]{16,}|ghp_[a-zA-Z0-9]{20,}|AKIA[0-9A-Z]{16})\b'),
    RegExp(r'\b(password|mot de passe|api[_ -]?key|secret[_ -]?key|bearer\s+\S+)\b', caseSensitive: false),
    RegExp(r'\b(?:\d[ -]*?){13,16}\b'), // potential credit card number
    RegExp(r'\b\d{3}-\d{2}-\d{4}\b'), // US SSN shape
  ];

  static bool containsSensitiveData(String text) {
    for (final pattern in _sensitivePatterns) {
      if (pattern.hasMatch(text)) return true;
    }
    return false;
  }
}

/// Hybrid contextual retriever ranking memories using:
/// - BM25-inspired keyword overlap (exact & prefix matching),
/// - optional cosine similarity when local embeddings are present, and
/// - a small recency boost.
///
/// Only memories meeting [minScore] are returned so irrelevant memories never
/// clutter the prompt context.
class MemoryRetriever {
  const MemoryRetriever._();

  static const Set<String> _stopWords = {
    'the', 'and', 'for', 'with', 'that', 'this', 'from', 'are', 'was', 'were',
    'have', 'has', 'had', 'not', 'but', 'you', 'your', 'can', 'will', 'would',
    'about', 'into', 'what', 'when', 'where', 'how', 'who', 'why', 'les', 'des',
    'une', 'est', 'sont', 'pour', 'avec', 'dans', 'sur', 'pas', 'plus', 'que',
    'qui', 'quoi', 'comment', 'mon', 'ton', 'son', 'mes', 'tes', 'ses',
  };

  static List<MemoryItem> retrieveRelevant({
    required String query,
    required List<MemoryItem> memories,
    List<double>? queryEmbedding,
    int limit = 4,
    double minScore = 0.25,
  }) {
    if (memories.isEmpty || query.trim().isEmpty) return const [];

    final queryTokens = _tokenize(query);
    if (queryTokens.isEmpty && (queryEmbedding == null || queryEmbedding.isEmpty)) {
      return const [];
    }

    final now = DateTime.now();
    final scored = <({MemoryItem item, double score})>[];

    for (final item in memories) {
      final contentTokens = _tokenize('${item.category} ${item.content}');
      final tokenScore = _bm25Lite(queryTokens, contentTokens);
      final embedScore = (queryEmbedding != null &&
              item.embedding != null &&
              queryEmbedding.length == item.embedding!.length)
          ? _cosine(queryEmbedding, item.embedding!).clamp(0.0, 1.0)
          : 0.0;

      final ageDays = now.difference(item.updatedAt).inDays.clamp(0, 365);
      final recency = (1.0 - (ageDays / 365.0)) * 0.08;

      final total = tokenScore + (embedScore * 0.85) + (tokenScore > 0 || embedScore > 0.35 ? recency : 0.0);
      if (total >= minScore) {
        scored.add((item: item, score: total));
      }
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.take(limit).map((e) => e.item).toList();
  }

  static List<String> _tokenize(String text) {
    final cleaned = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9àâäéèêëïîôöùûüÿç\s]'), ' ');
    return cleaned
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2 && !_stopWords.contains(t))
        .toList();
  }

  static double _bm25Lite(List<String> query, List<String> doc) {
    if (query.isEmpty || doc.isEmpty) return 0.0;
    final freq = <String, int>{};
    for (final token in doc) {
      freq[token] = (freq[token] ?? 0) + 1;
    }

    var score = 0.0;
    for (final q in query.toSet()) {
      final exact = freq[q] ?? 0;
      if (exact > 0) {
        score += (exact * 1.6) / (exact + 0.6);
      } else {
        final partial = doc.any(
          (d) => d.length >= 4 && q.length >= 4 && (d.startsWith(q) || q.startsWith(d)),
        );
        if (partial) score += 0.45;
      }
    }
    return score / math.sqrt(query.toSet().length);
  }

  static double _cosine(List<double> a, List<double> b) {
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA == 0 || normB == 0) return 0.0;
    return dot / (math.sqrt(normA) * math.sqrt(normB));
  }
}
