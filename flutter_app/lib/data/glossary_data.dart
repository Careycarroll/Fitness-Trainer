class GlossaryEntry {
  final String id;
  final String term;
  final String category;
  final String summary;
  final String? example;

  const GlossaryEntry({
    required this.id,
    required this.term,
    required this.category,
    required this.summary,
    this.example,
  });
}

const List<String> kGlossaryCategories = [
  'Effort & Progression',
  'Volume Landmarks',
  'Movement Patterns',
  'Conditioning Formats',
  'Data & Sync',
];

const List<GlossaryEntry> kGlossaryEntries = [
  // Effort & Progression
  GlossaryEntry(
    id: 'rir',
    term: 'RIR (Reps in Reserve)',
    category: 'Effort & Progression',
    summary:
        'How many clean reps you could still perform before reaching technical failure. RIR 0 is all-out failure; RIR 2 means stopping with two crisp reps left in the tank.',
    example: 'Hitting 8 reps at RIR 2 means you could likely perform 10 reps max.',
  ),
  GlossaryEntry(
    id: 'rpe',
    term: 'RPE (Rate of Perceived Exertion)',
    category: 'Effort & Progression',
    summary:
        'A 1–10 effort scale mirroring RIR: RPE 10 = RIR 0, RPE 8 = RIR 2, RPE 7 = RIR 3.',
    example: 'Prescribed sets at RPE 8 target stopping with 2 reps in reserve.',
  ),
  GlossaryEntry(
    id: 'e1rm',
    term: 'e1RM (RIR-Adjusted Epley)',
    category: 'Effort & Progression',
    summary:
        'Estimated one-rep max calculated as weight × (1 + effectiveReps / 30), where effectiveReps = min(12, reps + RIR). Capping at 12 prevents high-rep sets from inflating PR estimates.',
    example: '100 kg × 5 at RIR 2 uses 7 effective reps → ~123.3 kg e1RM.',
  ),
  GlossaryEntry(
    id: 'double-progression',
    term: 'Double Progression',
    category: 'Effort & Progression',
    summary:
        'Hold load steady while building reps from the bottom to the top of your target range; once every working set hits the top reps at target RIR, bump weight by one increment.',
    example: '3×6–8 @ 135 lb → build to 3×8 → move up to 140 lb × 6.',
  ),
  GlossaryEntry(
    id: 'adaptive-rest',
    term: 'RIR-Adaptive Rest Timer',
    category: 'Effort & Progression',
    summary:
        'Automatically extends rest when a working set is logged harder than target RIR (+30s/RIR for compounds, +15s/RIR for isolations, capped at +90s) so recovery keeps pace with fatigue.',
  ),
  GlossaryEntry(
    id: 'welcome-back-ramp',
    term: 'Welcome Back Re-Entry Ramp',
    category: 'Effort & Progression',
    summary:
        'After 10+ days without a completed workout, offers a 1-tap −10% load and −1 set ramp (with Undo) to rebuild momentum without excessive soreness.',
  ),

  // Volume Landmarks
  GlossaryEntry(
    id: 'mv',
    term: 'MV (Maintenance Volume)',
    category: 'Volume Landmarks',
    summary:
        'The lowest weekly effective set count needed to hold onto existing muscle mass during a busy week, cut, or deload.',
  ),
  GlossaryEntry(
    id: 'mev',
    term: 'MEV (Minimum Effective Volume)',
    category: 'Volume Landmarks',
    summary:
        'The fewest weekly effective sets that reliably drive new muscle growth. Mesocycles typically start near MEV in Week 1.',
  ),
  GlossaryEntry(
    id: 'mav',
    term: 'MAV (Maximum Adaptive Volume)',
    category: 'Volume Landmarks',
    summary:
        'The productive sweet spot where weekly volume maximizes hypertrophy stimulus relative to recovery cost.',
  ),
  GlossaryEntry(
    id: 'mrv',
    term: 'MRV (Maximum Recoverable Volume)',
    category: 'Volume Landmarks',
    summary:
        'The highest weekly volume you can recover from before performance drops and fatigue accumulates. Exceeding MRV signals it is time to trim sets or deload.',
  ),
  GlossaryEntry(
    id: 'effective-sets',
    term: 'Effective Sets',
    category: 'Volume Landmarks',
    summary:
        'Weekly working set totals excluding warm-ups. Primary muscles receive 1.0× per hard set; secondary synergists receive 0.5×.',
  ),
  GlossaryEntry(
    id: 'fatigue-budget',
    term: 'Fatigue Budget',
    category: 'Volume Landmarks',
    summary:
        'A live session cap summing each set’s exercise fatigueCost × setType × RIR weight, adjusted by your pre-workout Readiness score.',
  ),

  // Movement Patterns
  GlossaryEntry(
    id: 'pat-squat',
    term: 'Squat',
    category: 'Movement Patterns',
    summary:
        'Knee-dominant lower-body pressing emphasizing quads and glutes (e.g., Back Squat, Front Squat, Goblet Squat, Leg Press).',
  ),
  GlossaryEntry(
    id: 'pat-hinge',
    term: 'Hinge',
    category: 'Movement Patterns',
    summary:
        'Hip-dominant posterior-chain patterns targeting hamstrings, glutes, and erectors (e.g., Deadlift, Romanian Deadlift, Hip Thrust).',
  ),
  GlossaryEntry(
    id: 'pat-push-h',
    term: 'Horizontal Push (push_h)',
    category: 'Movement Patterns',
    summary:
        'Pressing away from the torso horizontally for chest, front delts, and triceps (e.g., Bench Press, Push-Up, Cable Chest Press).',
  ),
  GlossaryEntry(
    id: 'pat-push-v',
    term: 'Vertical Push (push_v)',
    category: 'Movement Patterns',
    summary:
        'Pressing overhead for shoulders, upper chest, and triceps (e.g., Overhead Press, Dumbbell Shoulder Press, Landmine Press).',
  ),
  GlossaryEntry(
    id: 'pat-pull-h',
    term: 'Horizontal Pull (pull_h)',
    category: 'Movement Patterns',
    summary:
        'Rowing toward the torso for upper/mid back, lats, rear delts, and biceps (e.g., Barbell Row, Seated Cable Row, Chest-Supported Row).',
  ),
  GlossaryEntry(
    id: 'pat-pull-v',
    term: 'Vertical Pull (pull_v)',
    category: 'Movement Patterns',
    summary:
        'Pulling downward from overhead for lats and upper back (e.g., Pull-Up, Chin-Up, Lat Pulldown).',
  ),
  GlossaryEntry(
    id: 'pat-lunge',
    term: 'Lunge & Split Squat',
    category: 'Movement Patterns',
    summary:
        'Single-leg lower-body movements improving symmetry, balance, and hip stability (e.g., Bulgarian Split Squat, Reverse Lunge).',
  ),
  GlossaryEntry(
    id: 'pat-carry',
    term: 'Carry / Core / Isolation / Explosive',
    category: 'Movement Patterns',
    summary:
        'Carries build grip and trunk stiffness; Core resists or produces spine motion; Isolation targets a single joint; Explosive develops rate of force.',
  ),

  // Conditioning Formats
  GlossaryEntry(
    id: 'amrap',
    term: 'AMRAP',
    category: 'Conditioning Formats',
    summary:
        'As Many Rounds (or Reps) As Possible inside a fixed time cap. Track total completed rounds plus extra reps.',
  ),
  GlossaryEntry(
    id: 'emom',
    term: 'EMOM',
    category: 'Conditioning Formats',
    summary:
        'Every Minute On the Minute. Start the prescribed work at the top of each minute; rest for whatever time remains in that minute.',
  ),
  GlossaryEntry(
    id: 'for-time',
    term: 'For Time',
    category: 'Conditioning Formats',
    summary:
        'Complete a fixed list of movements and rounds as quickly as possible, optionally bounded by a time cap.',
  ),
  GlossaryEntry(
    id: 'tabata',
    term: 'Tabata',
    category: 'Conditioning Formats',
    summary:
        'High-intensity intervals (classic 20s work / 10s rest × 8 rounds = 4 minutes).',
  ),
  GlossaryEntry(
    id: 'superset-circuit',
    term: 'Superset & Circuit',
    category: 'Conditioning Formats',
    summary:
        'Back-to-back exercises minimizing rest. Supersets pair 2 lifts (often antagonists for time efficiency); Circuits chain 3+ movements per round.',
  ),

  // Data & Sync
  GlossaryEntry(
    id: 'local-first',
    term: 'Local-First SQLite (Drift)',
    category: 'Data & Sync',
    summary:
        'All workouts, templates, meals, and metrics live strictly on your device in SQLite with zero accounts, zero cloud servers, and zero telemetry.',
  ),
  GlossaryEntry(
    id: 'trash-archive',
    term: '30-Day Recently Deleted Trash',
    category: 'Data & Sync',
    summary:
        'Deleting a workout moves it to Recently Deleted for 30 days so accidental taps are reversible. After 30 days it purges permanently with a sync tombstone.',
  ),
  GlossaryEntry(
    id: 'folder-sync',
    term: 'Safe Folder-Based Cross-Device Sync',
    category: 'Data & Sync',
    summary:
        'Each device writes only its own fitness_trainer_sync_<deviceId>.json file into a shared folder (Syncthing, Drive, iCloud, OneDrive), avoiding cloud conflict copies.',
  ),
  GlossaryEntry(
    id: 'pre-merge-checkpoint',
    term: 'Pre-Merge Safety Checkpoints',
    category: 'Data & Sync',
    summary:
        'Before any cross-device merge modifies local data, the app saves a local rollback snapshot (retaining the last 5) accessible in Settings → Preferences → Checkpoints.',
  ),
];
