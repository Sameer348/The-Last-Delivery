/// Moments the UI reacts to with sound and haptics. The game only reports
/// them; it never plays audio or touches platform services itself.
enum GameEvent {
  coin,
  shard,
  pickup,
  deliver,
  crash,

  /// Light knock (obstacle or a soft wall hit).
  bump,

  /// Hard wall impact.
  hardBump,

  /// Lightning flash (thunder follows a moment later).
  lightning,
  thunder,
}
