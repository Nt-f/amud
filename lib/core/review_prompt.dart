import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';

import 'analytics.dart';
import 'providers.dart';
import 'storage.dart';

/// Asks for a rating with the system's own sheet (App Store, Play), only
/// just after the reader finishes some learning: the day's daf, a perek, a
/// day of Tehillim, an aliyah. Never in the siddur, never on launch, and
/// only once the celebration is over and nothing else is open.
///
/// Kept in [Storage] under [reviewPromptKey], which isn't synced: each
/// device asks for itself.
const reviewPromptKey = 'reviewPrompt';

/// Finishes before the first ask, days of use before it, and days between
/// asks. Apple and Google limit the sheet further (Apple: three times a
/// year) and may not show it at all.
const reviewAfterFinishes = 3;
const reviewAfterDays = 7;
const reviewAgainAfterDays = 120;

class ReviewPromptState {
  final DateTime firstUse;
  final int finishes;
  final DateTime? lastAsked;
  const ReviewPromptState({required this.firstUse, this.finishes = 0, this.lastAsked});

  Map<String, Object?> toJson() => {
        'firstUse': firstUse.millisecondsSinceEpoch,
        'finishes': finishes,
        if (lastAsked != null) 'lastAsked': lastAsked!.millisecondsSinceEpoch,
      };

  static ReviewPromptState? fromJson(Object? j) {
    if (j is! Map) return null;
    final first = j['firstUse'];
    if (first is! int) return null;
    final last = j['lastAsked'];
    return ReviewPromptState(
      firstUse: DateTime.fromMillisecondsSinceEpoch(first),
      finishes: j['finishes'] is int ? j['finishes'] as int : 0,
      lastAsked: last is int ? DateTime.fromMillisecondsSinceEpoch(last) : null,
    );
  }
}

/// Whether to ask now, with [s] already counting the finish just made.
bool shouldAskForReview(ReviewPromptState s, DateTime now) =>
    s.finishes >= reviewAfterFinishes &&
    now.difference(s.firstUse) >= const Duration(days: reviewAfterDays) &&
    (s.lastAsked == null || now.difference(s.lastAsked!) >= const Duration(days: reviewAgainAfterDays));

/// Notes the first day the app is opened (once).
void noteFirstUse(Storage storage, {DateTime? now}) {
  if (ReviewPromptState.fromJson(storage.readJson<Object?>(reviewPromptKey, (j) => j)) != null) return;
  storage.writeJson(reviewPromptKey, ReviewPromptState(firstUse: now ?? DateTime.now()).toJson());
}

/// Counts a finish and returns the new state; [asked] marks it as asked.
ReviewPromptState countFinish(Storage storage, DateTime now) {
  final old = ReviewPromptState.fromJson(storage.readJson<Object?>(reviewPromptKey, (j) => j)) ?? ReviewPromptState(firstUse: now);
  final s = ReviewPromptState(firstUse: old.firstUse, finishes: old.finishes + 1, lastAsked: old.lastAsked);
  storage.writeJson(reviewPromptKey, s.toJson());
  return s;
}

/// Whether [context]'s screen is what the reader sees: its route on top of
/// its navigator, and so on up through every navigator it sits in (a tab's
/// reader under a dialog on the root navigator isn't), and its tab showing.
bool screenOnTop(BuildContext context) {
  if (!TickerMode.valuesOf(context).enabled) return false;
  BuildContext? c = context;
  while (c != null) {
    final route = ModalRoute.of(c);
    if (route != null && !route.isCurrent) return false;
    c = c.findAncestorStateOfType<NavigatorState>()?.context;
  }
  return true;
}

bool get _platformHasReviews =>
    !kIsWeb &&
    {TargetPlatform.iOS, TargetPlatform.android, TargetPlatform.macOS}.contains(defaultTargetPlatform);

/// Called where learning is finished, as the celebration starts. Waits for
/// the confetti or fireworks to end, then asks if [context]'s screen is
/// still the one on top (no dialog over it, not left).
void afterFinishedLearning(BuildContext context) {
  final ProviderContainer container;
  try {
    container = ProviderScope.containerOf(context, listen: false);
  } catch (_) {
    return;
  }
  final now = DateTime.now();
  final storage = container.read(storageProvider);
  final s = countFinish(storage, now);
  if (!_platformHasReviews || !shouldAskForReview(s, now)) return;
  Future<void>.delayed(const Duration(milliseconds: 4500), () async {
    if (!context.mounted || !screenOnTop(context)) return;
    try {
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      storage.writeJson(
        reviewPromptKey,
        ReviewPromptState(firstUse: s.firstUse, finishes: s.finishes, lastAsked: DateTime.now()).toJson(),
      );
      analytics.event('review_prompt', {'finishes': s.finishes});
      await review.requestReview();
    } catch (e) {
      debugPrint('Review prompt: $e');
    }
  });
}
