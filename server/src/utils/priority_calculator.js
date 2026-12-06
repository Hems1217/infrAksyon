/**
 * Road Damage VCI & Prioritization Formula Calculator
 *
 * Implements:
 * 1. Picture 2: Distress Weight Factors for Asphalt VCI and Concrete VCI
 *    SDwf = measure * weightFactor
 * 2. Picture 3: Visual Condition Index (VCI)
 *    VCI = max(0, 100 * (1 - sqrt(1 - ((100 - min(300, SDwf) / 3) / 100)^2)))
 * 3. Picture 1: Prioritization Formula
 *    P = 0.30*(100 - VCI) + 0.25*(TV) + 0.15*(RF) + 0.15*(CA) + 0.15*(EI)
 * 4. Admin Categorization:
 *    - Immediate Action     (P >= 70)
 *    - For Field Inspection (40 <= P < 70)
 *    - For Monitoring       (P < 40)
 */

const ASPHALT_WEIGHT_FACTORS = {
  'Cracking-Crocodile -Narrow': 3.5,
  'Cracking- Crocodile-Wide': 5.9,
  'Cracking-Transverse-Wide': 5.5,
  'Cracking-Transverse-Narrow': 3.3,
  'Edge Break (large)': 1.25,
  'Edge Break (medium)': 0.82,
  'Edge Break (small)': 0.41,
  'Patching': 1.25,
  'Potholes': 0.36,
  'Surface Failure': 0.18,
  'Rutting': 4.0,
  'Wearing Surface-Minor': 0.55,
  'Wearing Surface-Severe': 1.2,
};

const CONCRETE_WEIGHT_FACTORS = {
  'Cracking-Multiple -Narrow': 3.6,
  'Cracking-Transverse-Wide': 5.5,
  'Cracking-Transverse-Narrow': 3.5,
  'Spalling (spalling severity)': 3.0,
  'Faulting (faulting severity)': 4.2,
  'Shattered Slab': 1.36,
  'Scaling-Severe': 1.2,
  'Scaling-Minor': 0.55,
  'Joint Failure Deterioration': 0.13,
};

function getWeightFactor(roadType, distressType, damageType) {
  const isConcrete = String(roadType || '').toLowerCase().includes('concrete');
  const dist = String(distressType || '').trim();

  if (isConcrete && CONCRETE_WEIGHT_FACTORS[dist] !== undefined) {
    return CONCRETE_WEIGHT_FACTORS[dist];
  }
  if (!isConcrete && ASPHALT_WEIGHT_FACTORS[dist] !== undefined) {
    return ASPHALT_WEIGHT_FACTORS[dist];
  }
  if (CONCRETE_WEIGHT_FACTORS[dist] !== undefined) {
    return CONCRETE_WEIGHT_FACTORS[dist];
  }
  if (ASPHALT_WEIGHT_FACTORS[dist] !== undefined) {
    return ASPHALT_WEIGHT_FACTORS[dist];
  }

  // Fallback by primary damage type if distress string was custom
  const dmg = String(damageType || '').trim();
  if (dmg === 'Spalling') return 3.0;
  if (dmg === 'Faulting') return 4.2;
  if (dmg === 'Shattered Slab') return 1.36;
  if (dmg === 'Scaling') return 1.2;
  if (dmg === 'Rutting') return 4.0;
  if (dmg === 'Potholes') return 0.36;
  if (dmg === 'Cracking') return 3.5;
  return 1.0;
}

function computeVciFromSdwf(sdwf) {
  const safeSdwf = Math.max(0, Number(sdwf) || 0);
  const capped = Math.min(300, safeSdwf);
  const ratio = Math.max(0, Math.min(1, (100 - capped / 3) / 100));
  const insideSqrt = Math.max(0, 1 - ratio * ratio);
  const vci = Math.max(0, 100 * (1 - Math.sqrt(insideSqrt)));
  return Number(vci.toFixed(2));
}

function classifyPriorityScore(priorityScore) {
  const p = Number(priorityScore) || 0;
  if (p >= 70) return 'Immediate Action';
  if (p >= 40) return 'For Field Inspection';
  return 'For Monitoring';
}

function calculateRoadPriority({
  roadType,
  damageType,
  distressType,
  measureValue,
  tvScore,
  rfScore,
  caScore,
  eiScore,
}) {
  const measure = Math.max(0.1, Number(measureValue) || 1);
  const weightFactor = getWeightFactor(roadType, distressType, damageType);
  const sdwf = Number((measure * weightFactor).toFixed(2));
  const vci = computeVciFromSdwf(sdwf);
  const severityIndex = Number((100 - vci).toFixed(2));

  // If TV, RF, CA, EI are not explicitly provided, derive balanced baseline scores
  // from severity so user reports naturally span all 3 priority tiers based on size & distress.
  const tv = Number.isFinite(Number(tvScore))
    ? Math.max(0, Math.min(100, Number(tvScore)))
    : severityIndex;
  const rf = Number.isFinite(Number(rfScore))
    ? Math.max(0, Math.min(100, Number(rfScore)))
    : severityIndex;
  const ca = Number.isFinite(Number(caScore))
    ? Math.max(0, Math.min(100, Number(caScore)))
    : severityIndex;
  const ei = Number.isFinite(Number(eiScore))
    ? Math.max(0, Math.min(100, Number(eiScore)))
    : severityIndex;

  // Picture 1: P = 0.30(100 - VCI) + 0.25(TV) + 0.15(RF) + 0.15(CA) + 0.15(EI)
  const rawP =
    0.30 * (100 - vci) +
    0.25 * tv +
    0.15 * rf +
    0.15 * ca +
    0.15 * ei;

  const priorityScore = Number(Math.max(0, Math.min(100, rawP)).toFixed(2));
  const priorityCategory = classifyPriorityScore(priorityScore);

  return {
    measureValue: Number(measure.toFixed(2)),
    weightFactor,
    sdwf,
    vci,
    tvScore: Number(tv.toFixed(2)),
    rfScore: Number(rf.toFixed(2)),
    caScore: Number(ca.toFixed(2)),
    eiScore: Number(ei.toFixed(2)),
    priorityScore,
    priorityCategory,
  };
}

module.exports = {
  ASPHALT_WEIGHT_FACTORS,
  CONCRETE_WEIGHT_FACTORS,
  getWeightFactor,
  computeVciFromSdwf,
  classifyPriorityScore,
  calculateRoadPriority,
};
