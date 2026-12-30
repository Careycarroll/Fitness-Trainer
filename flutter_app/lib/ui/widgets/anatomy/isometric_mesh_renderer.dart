import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'iso_math.dart';

export 'iso_math.dart' show IsoMeshDetail, IsoShadingMode;

class _MeshTri {
  const _MeshTri(
    this.p0,
    this.p1,
    this.p2,
    this.depth,
    this.c0,
    this.c1,
    this.c2,
  );

  final Offset p0;
  final Offset p1;
  final Offset p2;
  final double depth;
  final Color c0;
  final Color c1;
  final Color c2;
}

class _CrossSection {
  const _CrossSection(
    this.t,
    this.rx,
    this.rz, {
    this.zShift = 0.0,
    this.frontBulge = 0.0,
    this.backBulge = 0.0,
  });

  final double t;
  final double rx;
  final double rz;
  final double zShift;

  /// Asymmetric anterior muscle contour boost (e.g. pec shelf, quad sweep).
  final double frontBulge;

  /// Asymmetric posterior muscle contour boost (e.g. glutes, calf belly, lats).
  final double backBulge;
}

/// Renders a procedural flat- or smooth-shaded 3D anatomical mannequin
/// skinned to [skel], drawn in a single GPU `Canvas.drawVertices` call.
///
/// Returns `(totalTris, visibleTris)` for diagnostics / comparison UI.
({int totalTris, int visibleTris}) paintLowPolyIsoMannequin({
  required Canvas canvas,
  required Size size,
  required IsoExerciseSpec spec,
  required SolvedIsoSkeleton skel,
  required IsoMeshDetail detail,
  required IsoShadingMode shadingMode,
  required double yawDeg,
  required double pitchDeg,
  required double glowIntensity,
  required Color primaryColor,
  Color? secondaryColor,
  required Color baseBodyColor,
  required Color propColor,
  required Color benchColor,
  required Color floorColor,
}) {
  final effectiveSecondary =
      secondaryColor ?? Color.lerp(primaryColor, Colors.amber, 0.35)!;

  final scale = math.min(size.width, size.height) * 0.43;
  final cx = size.width * 0.5;
  final cy = size.height * 0.84;

  final yawRad = yawDeg * math.pi / 180.0;
  final pitchRad = pitchDeg * math.pi / 180.0;
  final cosY = math.cos(yawRad);
  final sinY = math.sin(yawRad);
  final cosP = math.cos(pitchRad);
  final sinP = math.sin(pitchRad);

  final int limbSides;
  final int torsoSides;
  final int headSides;
  final int plateSides;
  final int barSlices;
  final int barSides;
  final int bandSubdiv;
  final int jointLatSteps;
  final int jointLonSides;
  switch (detail) {
    case IsoMeshDetail.low:
      limbSides = 6;
      torsoSides = 8;
      headSides = 6;
      plateSides = 8;
      barSlices = 12;
      barSides = 5;
      bandSubdiv = 1;
      jointLatSteps = 3;
      jointLonSides = 5;
    case IsoMeshDetail.medium:
      limbSides = 10;
      torsoSides = 12;
      headSides = 10;
      plateSides = 14;
      barSlices = 16;
      barSides = 6;
      bandSubdiv = 1;
      jointLatSteps = 4;
      jointLonSides = 8;
    case IsoMeshDetail.high:
      limbSides = 14;
      torsoSides = 18;
      headSides = 12;
      plateSides = 20;
      barSlices = 20;
      barSides = 8;
      bandSubdiv = 2;
      jointLatSteps = 5;
      jointLonSides = 12;
  }

  ({Offset pt, double depth}) proj(Vec3 p) {
    final x1 = p.x * cosY + p.z * sinY;
    final z1 = -p.x * sinY + p.z * cosY;
    final y2 = p.y * cosP - z1 * sinP;
    final z2 = p.y * sinP + z1 * cosP;
    return (pt: Offset(cx + x1 * scale, cy - y2 * scale), depth: z2);
  }

  Vec3 toCamNormal(Vec3 n) {
    final x1 = n.x * cosY + n.z * sinY;
    final z1 = -n.x * sinY + n.z * cosY;
    final y2 = n.y * cosP - z1 * sinP;
    final z2 = n.y * sinP + z1 * cosP;
    return Vec3(x1, y2, z2);
  }

  // Camera world-space view direction (points from origin toward viewer)
  final camViewDir = Vec3(
    -sinY * cosP,
    sinP,
    cosY * cosP,
  ).normalized();

  // 1. Isometric floor grid at y = 0
  final gridPaint = Paint()
    ..color = floorColor
    ..strokeWidth = 1.0;
  const extent = 0.85;
  const steps = 4;
  for (var i = -steps; i <= steps; i++) {
    final v = (i / steps) * extent;
    canvas.drawLine(
      proj(Vec3(-extent, 0, v)).pt,
      proj(Vec3(extent, 0, v)).pt,
      gridPaint,
    );
    canvas.drawLine(
      proj(Vec3(v, 0, -extent)).pt,
      proj(Vec3(v, 0, extent)).pt,
      gridPaint,
    );
  }

  // Ground shadow under pelvis
  final shadowCenter = proj(Vec3(skel.pelvis.x, 0.0, skel.pelvis.z)).pt;
  canvas.drawOval(
    Rect.fromCenter(
      center: shadowCenter,
      width: scale * 0.64,
      height: scale * 0.22,
    ),
    Paint()..color = Colors.black.withValues(alpha: 0.20),
  );

  // Directional key + cool rim lighting + Blinn-Phong half-vector
  final keyLight = const Vec3(-0.42, 0.74, 0.52).normalized();
  final rimLight = const Vec3(0.65, 0.35, -0.67).normalized();
  final halfVec = (keyLight + camViewDir).normalized();

  var totalTris = 0;
  final tris = <_MeshTri>[];

  Color shadeNormal(
    Vec3 normal,
    Color baseColor, {
    double emissiveWeight = 0.0,
    double specStrength = 0.14,
  }) {
    final diff = math.max(0.0, normal.dot(keyLight));
    final rim = math.max(0.0, normal.dot(rimLight));
    final ndoth = math.max(0.0, normal.dot(halfVec));
    // Crisp low-cost Blinn-Phong highlight (pow 12)
    final spec2 = ndoth * ndoth;
    final spec4 = spec2 * spec2;
    final spec = spec4 * spec4 * spec4 * specStrength;

    final lum = (0.33 + 0.57 * diff + 0.16 * rim + spec).clamp(0.24, 1.14);
    if (lum < 1.0) {
      final shaded = Color.lerp(Colors.black, baseColor, lum)!;
      if (emissiveWeight > 0.01) {
        return Color.lerp(
          shaded,
          primaryColor,
          (0.18 * emissiveWeight * glowIntensity).clamp(0.0, 0.35),
        )!;
      }
      return shaded;
    }
    return Color.lerp(baseColor, Colors.white, ((lum - 1.0) * 0.55).clamp(0.0, 0.38))!;
  }

  void emitTri(
    Vec3 v0,
    Vec3 v1,
    Vec3 v2,
    Color baseColor, {
    Vec3? n0,
    Vec3? n1,
    Vec3? n2,
    double emissiveWeight = 0.0,
    double specStrength = 0.14,
    bool cullBackface = true,
  }) {
    totalTris++;
    final e1 = v1 - v0;
    final e2 = v2 - v0;
    final n = e1.cross(e2);
    final nLen = n.length;
    if (nLen < 1e-7) return;
    final faceNormal = n * (1.0 / nLen);

    if (cullBackface) {
      final camN = toCamNormal(faceNormal);
      if (camN.z <= -0.02) return;
    }

    final p0 = proj(v0);
    final p1 = proj(v1);
    final p2 = proj(v2);
    final depth = (p0.depth + p1.depth + p2.depth) / 3.0;

    if (shadingMode == IsoShadingMode.smooth &&
        n0 != null &&
        n1 != null &&
        n2 != null) {
      tris.add(
        _MeshTri(
          p0.pt,
          p1.pt,
          p2.pt,
          depth,
          shadeNormal(
            n0,
            baseColor,
            emissiveWeight: emissiveWeight,
            specStrength: specStrength,
          ),
          shadeNormal(
            n1,
            baseColor,
            emissiveWeight: emissiveWeight,
            specStrength: specStrength,
          ),
          shadeNormal(
            n2,
            baseColor,
            emissiveWeight: emissiveWeight,
            specStrength: specStrength,
          ),
        ),
      );
    } else {
      final c = shadeNormal(
        faceNormal,
        baseColor,
        emissiveWeight: emissiveWeight,
        specStrength: specStrength,
      );
      tris.add(_MeshTri(p0.pt, p1.pt, p2.pt, depth, c, c, c));
    }
  }

  final spineVec = (skel.chest - skel.pelvis).normalized();
  final shoulderVec = (skel.rightShoulder - skel.leftShoulder).normalized();
  final torsoFwd = spineVec.cross(shoulderVec).normalized();

  ({Color color, double emissive}) resolveMuscleStyle(
    String region, {
    Vec3? faceNormal,
  }) {
    final fwdDot = faceNormal?.dot(torsoFwd);
    final sideDot = faceNormal?.dot(shoulderVec);
    final weight = resolveAnatomicalActivation(
      spec: spec,
      region: region,
      fwdDot: fwdDot,
      sideDot: sideDot,
    );
    if (weight <= 0.01) {
      return (color: baseBodyColor, emissive: 0.0);
    }
    if (weight >= 0.8) {
      final col = Color.lerp(
        baseBodyColor,
        primaryColor,
        (0.40 + 0.56 * glowIntensity).clamp(0.0, 0.96),
      )!;
      return (color: col, emissive: 1.0);
    }
    final col = Color.lerp(
      baseBodyColor,
      effectiveSecondary,
      (0.24 + 0.28 * glowIntensity).clamp(0.0, 0.62),
    )!;
    return (color: col, emissive: 0.35);
  }

  List<_CrossSection> expandRings(List<_CrossSection> baseRings) {
    if (bandSubdiv <= 1 || baseRings.length < 2) return baseRings;
    final out = <_CrossSection>[];
    for (var i = 0; i < baseRings.length - 1; i++) {
      final a = baseRings[i];
      final b = baseRings[i + 1];
      out.add(a);
      for (var k = 1; k < bandSubdiv; k++) {
        final u = k / bandSubdiv;
        final s = u * u * (3.0 - 2.0 * u);
        out.add(
          _CrossSection(
            a.t + (b.t - a.t) * u,
            a.rx + (b.rx - a.rx) * s,
            a.rz + (b.rz - a.rz) * s,
            zShift: a.zShift + (b.zShift - a.zShift) * s,
            frontBulge: a.frontBulge + (b.frontBulge - a.frontBulge) * s,
            backBulge: a.backBulge + (b.backBulge - a.backBulge) * s,
          ),
        );
      }
    }
    out.add(baseRings.last);
    return out;
  }

  /// Generates a lofted 3D anatomical mesh along bone `[a] -> [b]` using
  /// asymmetric anatomical cross-section rings, with smooth vertex normals.
  void addLoftedLimb({
    required Vec3 a,
    required Vec3 b,
    required Vec3 forwardHint,
    required List<_CrossSection> rings,
    required int sides,
    required String region,
    String Function(double bandMidT)? regionAtT,
    Color? overrideColor,
    double specStrength = 0.14,
    bool capStart = true,
    bool capEnd = true,
    bool subdivide = true,
  }) {
    final axis = b - a;
    final len = axis.length;
    if (len < 1e-4) return;
    final up = axis * (1.0 / len);

    var fwd = forwardHint - up * forwardHint.dot(up);
    if (fwd.length < 1e-4) {
      final alt = up.z.abs() < 0.85 ? const Vec3(0, 0, 1) : const Vec3(1, 0, 0);
      fwd = alt - up * alt.dot(up);
    }
    fwd = fwd.normalized();
    final right = up.cross(fwd).normalized();
    fwd = right.cross(up).normalized();

    final usedRings = subdivide ? expandRings(rings) : rings;
    final ringVerts = <List<Vec3>>[];
    final ringNorms = <List<Vec3>>[];

    for (var r = 0; r < usedRings.length; r++) {
      final cs = usedRings[r];
      final center = a + axis * cs.t + fwd * cs.zShift;

      final prev = usedRings[math.max(0, r - 1)];
      final next = usedRings[math.min(usedRings.length - 1, r + 1)];
      final dt = math.max(0.05, (next.t - prev.t) * len);
      final drAvg = ((next.rx + next.rz) - (prev.rx + prev.rz)) * 0.5;
      final slopeTilt = (-drAvg / dt).clamp(-0.6, 0.6);

      final verts = <Vec3>[];
      final norms = <Vec3>[];
      for (var s = 0; s < sides; s++) {
        final ang = (s / sides) * math.pi * 2.0;
        final c = math.cos(ang);
        final sn = math.sin(ang);
        final rzLocal = cs.rz +
            (sn > 0 ? cs.frontBulge * sn : cs.backBulge * (-sn));
        verts.add(center + right * (cs.rx * c) + fwd * (rzLocal * sn));
        final nx = cs.rx > 1e-4 ? c / cs.rx : c;
        final nz = rzLocal > 1e-4 ? sn / rzLocal : sn;
        final radial = (right * nx + fwd * nz).normalized();
        norms.add((radial + up * slopeTilt).normalized());
      }
      ringVerts.add(verts);
      ringNorms.add(norms);
    }

    for (var r = 0; r < ringVerts.length - 1; r++) {
      final r0 = ringVerts[r];
      final r1 = ringVerts[r + 1];
      final n0Ring = ringNorms[r];
      final n1Ring = ringNorms[r + 1];
      final bandMidT = (usedRings[r].t + usedRings[r + 1].t) * 0.5;
      final bandRegion = regionAtT != null ? regionAtT(bandMidT) : region;

      for (var s = 0; s < sides; s++) {
        final next = (s + 1) % sides;
        final v00 = r0[s];
        final v01 = r0[next];
        final v10 = r1[s];
        final v11 = r1[next];

        final midNormal = (v10 - v00).cross(v01 - v00).normalized();
        final Color baseCol;
        final double emissive;
        if (overrideColor != null) {
          baseCol = overrideColor;
          emissive = 0.0;
        } else {
          final style = resolveMuscleStyle(bandRegion, faceNormal: midNormal);
          baseCol = style.color;
          emissive = style.emissive;
        }

        emitTri(
          v00,
          v11,
          v01,
          baseCol,
          n0: n0Ring[s],
          n1: n1Ring[next],
          n2: n0Ring[next],
          emissiveWeight: emissive,
          specStrength: specStrength,
        );
        emitTri(
          v00,
          v10,
          v11,
          baseCol,
          n0: n0Ring[s],
          n1: n1Ring[s],
          n2: n1Ring[next],
          emissiveWeight: emissive,
          specStrength: specStrength,
        );
      }
    }

    if (ringVerts.isNotEmpty) {
      if (capStart) {
        final botCenter =
            a + axis * usedRings.first.t + fwd * usedRings.first.zShift;
        final startRegion =
            regionAtT != null ? regionAtT(usedRings.first.t) : region;
        final style = overrideColor != null
            ? (color: overrideColor, emissive: 0.0)
            : resolveMuscleStyle(startRegion);
        final downNorm = up * -1.0;
        for (var s = 0; s < sides; s++) {
          final next = (s + 1) % sides;
          emitTri(
            botCenter,
            ringVerts.first[s],
            ringVerts.first[next],
            style.color,
            n0: downNorm,
            n1: downNorm,
            n2: downNorm,
            emissiveWeight: style.emissive,
            specStrength: specStrength,
          );
        }
      }
      if (capEnd) {
        final topCenter =
            a + axis * usedRings.last.t + fwd * usedRings.last.zShift;
        final endRegion =
            regionAtT != null ? regionAtT(usedRings.last.t) : region;
        final style = overrideColor != null
            ? (color: overrideColor, emissive: 0.0)
            : resolveMuscleStyle(endRegion);
        for (var s = 0; s < sides; s++) {
          final next = (s + 1) % sides;
          emitTri(
            topCenter,
            ringVerts.last[next],
            ringVerts.last[s],
            style.color,
            n0: up,
            n1: up,
            n2: up,
            emissiveWeight: style.emissive,
            specStrength: specStrength,
          );
        }
      }
    }
  }

  /// Generates a smooth articulated ball-joint sphere at [center] to bridge
  /// adjacent limb segments cleanly without flat end-cap intersections.
  void addJointSphere({
    required Vec3 center,
    required double radius,
    required String region,
    Color? overrideColor,
  }) {
    final topNorm = const Vec3(0, 1, 0);
    final botNorm = const Vec3(0, -1, 0);
    final topVert = center + topNorm * radius;
    final botVert = center + botNorm * radius;

    final rings = <List<Vec3>>[];
    final norms = <List<Vec3>>[];
    for (var i = 1; i < jointLatSteps; i++) {
      final phi = (i / jointLatSteps) * math.pi;
      final sinPhi = math.sin(phi);
      final cosPhi = math.cos(phi);
      final rVerts = <Vec3>[];
      final rNorms = <Vec3>[];
      for (var j = 0; j < jointLonSides; j++) {
        final theta = (j / jointLonSides) * math.pi * 2.0;
        final n = Vec3(
          sinPhi * math.cos(theta),
          cosPhi,
          sinPhi * math.sin(theta),
        );
        rNorms.add(n);
        rVerts.add(center + n * radius);
      }
      rings.add(rVerts);
      norms.add(rNorms);
    }

    if (rings.isEmpty) return;

    ({Color color, double emissive}) styleFor(Vec3 normal) {
      if (overrideColor != null) return (color: overrideColor, emissive: 0.0);
      return resolveMuscleStyle(region, faceNormal: normal);
    }

    for (var j = 0; j < jointLonSides; j++) {
      final next = (j + 1) % jointLonSides;
      final st = styleFor(topNorm);
      emitTri(
        topVert,
        rings.first[next],
        rings.first[j],
        st.color,
        n0: topNorm,
        n1: norms.first[next],
        n2: norms.first[j],
        emissiveWeight: st.emissive,
      );
    }

    for (var i = 0; i < rings.length - 1; i++) {
      final r0 = rings[i];
      final r1 = rings[i + 1];
      final n0 = norms[i];
      final n1 = norms[i + 1];
      for (var j = 0; j < jointLonSides; j++) {
        final next = (j + 1) % jointLonSides;
        final st = styleFor(n0[j]);
        emitTri(
          r0[j],
          r0[next],
          r1[next],
          st.color,
          n0: n0[j],
          n1: n0[next],
          n2: n1[next],
          emissiveWeight: st.emissive,
        );
        emitTri(
          r0[j],
          r1[next],
          r1[j],
          st.color,
          n0: n0[j],
          n1: n1[next],
          n2: n1[j],
          emissiveWeight: st.emissive,
        );
      }
    }

    for (var j = 0; j < jointLonSides; j++) {
      final next = (j + 1) % jointLonSides;
      final st = styleFor(botNorm);
      emitTri(
        botVert,
        rings.last[j],
        rings.last[next],
        st.color,
        n0: botNorm,
        n1: norms.last[j],
        n2: norms.last[next],
        emissiveWeight: st.emissive,
      );
    }
  }

  // Helper to build a rectangular 3D box/pad between [a] and [b]
  void addBenchPad(Vec3 a, Vec3 b, double halfWidth, double halfThick, Color color) {
    addLoftedLimb(
      a: a,
      b: b,
      forwardHint: const Vec3(0, 1, 0),
      rings: [
        _CrossSection(0.0, halfWidth, halfThick),
        _CrossSection(1.0, halfWidth, halfThick),
      ],
      sides: 6,
      region: 'prop',
      overrideColor: color,
      specStrength: 0.08,
      subdivide: false,
    );
  }

  void addPost(Vec3 a, Vec3 b, double radius, Color color) {
    addLoftedLimb(
      a: a,
      b: b,
      forwardHint: const Vec3(0, 0, 1),
      rings: [
        _CrossSection(0.0, radius, radius),
        _CrossSection(1.0, radius, radius),
      ],
      sides: 6,
      region: 'prop',
      overrideColor: color,
      specStrength: 0.10,
      subdivide: false,
    );
  }

  // =========================================================================
  // 2. ENVIRONMENT / BENCH / RACK PROPS
  // =========================================================================
  final legColor = benchColor.withValues(alpha: 0.80);
  switch (spec.prop) {
    case IsoPropType.flatBenchBarbell:
    case IsoPropType.flatBenchDumbbells:
      addBenchPad(const Vec3(0, 0.42, -0.58), const Vec3(0, 0.42, 0.34), 0.16, 0.04, benchColor);
      addPost(const Vec3(0, 0.40, -0.44), const Vec3(0, 0.01, -0.44), 0.028, legColor);
      addPost(const Vec3(0, 0.40, 0.22), const Vec3(0, 0.01, 0.22), 0.028, legColor);
    case IsoPropType.inclineBenchBarbell:
    case IsoPropType.inclineBenchDumbbells:
      addBenchPad(const Vec3(0, 0.94, -0.60), const Vec3(0, 0.42, -0.02), 0.16, 0.04, benchColor);
      addBenchPad(const Vec3(0, 0.42, -0.02), const Vec3(0, 0.42, 0.28), 0.16, 0.04, benchColor);
      addPost(const Vec3(0, 0.72, -0.38), const Vec3(0, 0.01, -0.38), 0.028, legColor);
      addPost(const Vec3(0, 0.40, 0.18), const Vec3(0, 0.01, 0.22), 0.028, legColor);
    case IsoPropType.declineBenchBarbell:
    case IsoPropType.declineBenchDumbbells:
      addBenchPad(const Vec3(0, 0.26, -0.58), const Vec3(0, 0.48, 0.12), 0.16, 0.04, benchColor);
      addPost(const Vec3(0, 0.28, -0.45), const Vec3(0, 0.01, -0.45), 0.028, legColor);
      addPost(const Vec3(0, 0.46, 0.08), const Vec3(0, 0.01, 0.08), 0.028, legColor);
    case IsoPropType.seatedBenchBarbell:
    case IsoPropType.seatedBenchDumbbells:
    case IsoPropType.seatedBenchNone:
      addBenchPad(const Vec3(0, 0.44, -0.22), const Vec3(0, 0.44, 0.22), 0.16, 0.04, benchColor);
      addBenchPad(const Vec3(0, 0.44, -0.20), const Vec3(0, 1.04, -0.28), 0.15, 0.035, benchColor);
      addPost(const Vec3(0, 0.42, -0.16), const Vec3(0, 0.01, -0.16), 0.028, legColor);
      addPost(const Vec3(0, 0.42, 0.16), const Vec3(0, 0.01, 0.16), 0.028, legColor);
    case IsoPropType.hipThrustBenchBarbell:
      addBenchPad(const Vec3(-0.34, 0.42, -0.34), const Vec3(0.34, 0.42, -0.34), 0.16, 0.05, benchColor);
      addPost(const Vec3(-0.28, 0.40, -0.34), const Vec3(-0.28, 0.01, -0.34), 0.028, legColor);
      addPost(const Vec3(0.28, 0.40, -0.34), const Vec3(0.28, 0.01, -0.34), 0.028, legColor);
    case IsoPropType.pullupBar:
      addPost(const Vec3(-0.56, 0.01, 0.0), const Vec3(-0.56, 2.02, 0.0), 0.024, legColor);
      addPost(const Vec3(0.56, 0.01, 0.0), const Vec3(0.56, 2.02, 0.0), 0.024, legColor);
      addPost(const Vec3(-0.58, 2.00, 0.0), const Vec3(0.58, 2.00, 0.0), 0.020, propColor);
    case IsoPropType.dipBars:
      addPost(const Vec3(-0.30, 0.01, -0.25), const Vec3(-0.30, 1.12, -0.25), 0.022, legColor);
      addPost(const Vec3(0.30, 0.01, -0.25), const Vec3(0.30, 1.12, -0.25), 0.022, legColor);
      addPost(const Vec3(-0.30, 1.12, -0.30), const Vec3(-0.30, 1.12, 0.30), 0.022, propColor);
      addPost(const Vec3(0.30, 1.12, -0.30), const Vec3(0.30, 1.12, 0.30), 0.022, propColor);
    case IsoPropType.plyoBox:
      addBenchPad(const Vec3(0, 0.22, 0.14), const Vec3(0, 0.22, 0.62), 0.26, 0.22, benchColor);
    case IsoPropType.sled:
      addBenchPad(const Vec3(0, 0.16, 0.44), const Vec3(0, 0.16, 0.86), 0.28, 0.14, benchColor);
      addPost(const Vec3(-0.18, 0.22, 0.50), const Vec3(-0.18, 1.15, 0.50), 0.022, propColor);
      addPost(const Vec3(0.18, 0.22, 0.50), const Vec3(0.18, 1.15, 0.50), 0.022, propColor);
    case IsoPropType.cableHigh:
    case IsoPropType.cableMid:
    case IsoPropType.cableLow:
      final anchorY = spec.prop == IsoPropType.cableHigh
          ? 1.92
          : (spec.prop == IsoPropType.cableMid ? 1.18 : 0.24);
      final anchor = Vec3(0.0, anchorY, 0.78);
      addPost(const Vec3(0.0, 0.01, 0.78), const Vec3(0.0, 1.98, 0.78), 0.032, legColor);
      // Thin cable lines to both hands
      final cablePaint = Paint()
        ..color = propColor.withValues(alpha: 0.7)
        ..strokeWidth = 1.6;
      final pAnchor = proj(anchor).pt;
      canvas.drawLine(pAnchor, proj(skel.leftHand).pt, cablePaint);
      canvas.drawLine(pAnchor, proj(skel.rightHand).pt, cablePaint);
    default:
      break;
  }

  // =========================================================================
  // 3. ANATOMICAL MANNEQUIN (Sculpted asymmetric cross-sections + 22 muscles)
  // =========================================================================

  // Continuous Sculpted 3D Pelvis -> Waist -> Abs/Erectors -> Pecs/Lats -> Traps
  addLoftedLimb(
    a: skel.pelvis - spineVec * 0.08,
    b: skel.chest + spineVec * 0.05,
    forwardHint: torsoFwd,
    rings: detail == IsoMeshDetail.low
        ? const [
            _CrossSection(0.0, 0.135, 0.095, zShift: -0.018, backBulge: 0.015),
            _CrossSection(0.16, 0.176, 0.122, zShift: -0.024, backBulge: 0.026),
            _CrossSection(0.34, 0.136, 0.096, zShift: -0.002),
            _CrossSection(0.68, 0.184, 0.122, zShift: 0.010, frontBulge: 0.016),
            _CrossSection(0.92, 0.204, 0.118, zShift: 0.008, frontBulge: 0.012),
            _CrossSection(1.0, 0.108, 0.082),
          ]
        : const [
            _CrossSection(0.0, 0.135, 0.094, zShift: -0.018, backBulge: 0.018),
            _CrossSection(0.14, 0.178, 0.120, zShift: -0.024, backBulge: 0.032),
            _CrossSection(0.28, 0.140, 0.098, zShift: -0.004),
            _CrossSection(0.44, 0.130, 0.096, zShift: 0.005, frontBulge: 0.008),
            _CrossSection(0.64, 0.178, 0.118, zShift: 0.010, frontBulge: 0.012, backBulge: 0.014),
            _CrossSection(0.81, 0.206, 0.126, zShift: 0.015, frontBulge: 0.024, backBulge: 0.012),
            _CrossSection(0.93, 0.208, 0.114, zShift: 0.006, frontBulge: 0.008),
            _CrossSection(1.0, 0.108, 0.080),
          ],
    sides: torsoSides,
    region: 'torso_mid',
    regionAtT: (t) {
      if (t < 0.26) return 'glutes';
      if (t < 0.50) return 'torso_lower';
      if (t < 0.72) return 'torso_mid';
      if (t < 0.90) return 'torso_upper';
      return 'torso_traps';
    },
  );

  // Neck + Sculpted Head
  addLoftedLimb(
    a: skel.chest + spineVec * 0.02,
    b: skel.head + spineVec * 0.10,
    forwardHint: torsoFwd,
    rings: const [
      _CrossSection(0.0, 0.062, 0.062),
      _CrossSection(0.28, 0.054, 0.054),
      _CrossSection(0.45, 0.084, 0.095, zShift: 0.012),
      _CrossSection(0.72, 0.098, 0.112, zShift: 0.016),
      _CrossSection(0.92, 0.074, 0.082, zShift: 0.004),
      _CrossSection(1.0, 0.024, 0.024),
    ],
    sides: headSides,
    region: 'neck',
    regionAtT: (t) => t < 0.34 ? 'neck' : 'head',
    capStart: false,
  );

  // Thighs (quad anterior sweep + hamstring posterior contour)
  final thighRings = detail == IsoMeshDetail.low
      ? const [
          _CrossSection(0.04, 0.090, 0.094),
          _CrossSection(0.48, 0.084, 0.088, zShift: 0.006, frontBulge: 0.014, backBulge: 0.008),
          _CrossSection(0.96, 0.058, 0.058),
        ]
      : const [
          _CrossSection(0.04, 0.090, 0.094),
          _CrossSection(0.32, 0.094, 0.094, zShift: 0.008, frontBulge: 0.018, backBulge: 0.010),
          _CrossSection(0.70, 0.068, 0.070, zShift: 0.004, frontBulge: 0.010),
          _CrossSection(0.96, 0.058, 0.058),
        ];
  for (final leg in [
    (skel.leftHip, skel.leftKnee, 'thigh_left'),
    (skel.rightHip, skel.rightKnee, 'thigh_right'),
  ]) {
    addJointSphere(center: leg.$1, radius: 0.090, region: leg.$3);
    addLoftedLimb(
      a: leg.$1,
      b: leg.$2,
      forwardHint: torsoFwd,
      rings: thighRings,
      sides: limbSides,
      region: leg.$3,
      capStart: false,
      capEnd: false,
    );
    addJointSphere(center: leg.$2, radius: 0.058, region: leg.$3);
  }

  // Shins (gastrocnemius posterior belly)
  final shinRings = detail == IsoMeshDetail.low
      ? const [
          _CrossSection(0.05, 0.056, 0.057),
          _CrossSection(0.35, 0.060, 0.062, zShift: -0.010, backBulge: 0.014),
          _CrossSection(0.96, 0.036, 0.037),
        ]
      : const [
          _CrossSection(0.05, 0.056, 0.057),
          _CrossSection(0.28, 0.064, 0.064, zShift: -0.012, backBulge: 0.018),
          _CrossSection(0.68, 0.044, 0.046, zShift: -0.004),
          _CrossSection(0.96, 0.036, 0.037),
        ];
  for (final shin in [
    (skel.leftKnee, skel.leftAnkle, 'shin_left'),
    (skel.rightKnee, skel.rightAnkle, 'shin_right'),
  ]) {
    addLoftedLimb(
      a: shin.$1,
      b: shin.$2,
      forwardHint: torsoFwd,
      rings: shinRings,
      sides: limbSides,
      region: shin.$3,
      capStart: false,
      capEnd: false,
    );
    addJointSphere(center: shin.$2, radius: 0.037, region: shin.$3);
  }

  // Athletic Shoes
  for (final ankle in [skel.leftAnkle, skel.rightAnkle]) {
    addLoftedLimb(
      a: ankle + const Vec3(0, -0.03, -0.05),
      b: ankle + const Vec3(0, -0.03, 0.16),
      forwardHint: const Vec3(0, 1, 0),
      rings: const [
        _CrossSection(0.0, 0.042, 0.038),
        _CrossSection(0.55, 0.046, 0.036),
        _CrossSection(1.0, 0.038, 0.022),
      ],
      sides: math.max(6, limbSides - 2),
      region: 'feet',
      overrideColor: Color.lerp(baseBodyColor, Colors.black, 0.25)!,
      subdivide: false,
    );
  }

  // Arms (deltoid cap -> bicep/tricep upper arm -> elbow -> forearm -> fist)
  final upperArmRings = detail == IsoMeshDetail.low
      ? const [
          _CrossSection(0.06, 0.070, 0.070),
          _CrossSection(0.48, 0.056, 0.058, frontBulge: 0.008, backBulge: 0.008),
          _CrossSection(0.95, 0.044, 0.044),
        ]
      : const [
          _CrossSection(0.06, 0.072, 0.072),
          _CrossSection(0.26, 0.064, 0.064, frontBulge: 0.008, backBulge: 0.010),
          _CrossSection(0.58, 0.055, 0.056, frontBulge: 0.010, backBulge: 0.008),
          _CrossSection(0.95, 0.044, 0.044),
        ];

  final forearmRings = detail == IsoMeshDetail.low
      ? const [
          _CrossSection(0.05, 0.044, 0.044),
          _CrossSection(0.42, 0.045, 0.047),
          _CrossSection(0.94, 0.034, 0.034),
        ]
      : const [
          _CrossSection(0.05, 0.044, 0.044),
          _CrossSection(0.30, 0.047, 0.049),
          _CrossSection(0.84, 0.032, 0.033),
          _CrossSection(0.94, 0.034, 0.034),
        ];

  for (final arm in [
    (
      skel.leftShoulder,
      skel.leftElbow,
      skel.leftHand,
      'shoulder_left',
      'upper_arm_left',
      'forearm_left',
    ),
    (
      skel.rightShoulder,
      skel.rightElbow,
      skel.rightHand,
      'shoulder_right',
      'upper_arm_right',
      'forearm_right',
    ),
  ]) {
    addJointSphere(center: arm.$1, radius: 0.072, region: arm.$4);
    addLoftedLimb(
      a: arm.$1,
      b: arm.$2,
      forwardHint: torsoFwd,
      rings: upperArmRings,
      sides: limbSides,
      region: arm.$5,
      capStart: false,
      capEnd: false,
    );
    addJointSphere(center: arm.$2, radius: 0.044, region: arm.$5);
    addLoftedLimb(
      a: arm.$2,
      b: arm.$3,
      forwardHint: torsoFwd,
      rings: forearmRings,
      sides: limbSides,
      region: arm.$6,
      capStart: false,
      capEnd: false,
    );
    addJointSphere(center: arm.$3, radius: 0.035, region: arm.$6);
  }

  // =========================================================================
  // 4. HANDHELD 3D EQUIPMENT PROPS
  // =========================================================================
  void add3dBarbell(Vec3 center, Vec3 axisDir) {
    final leftEnd = center - axisDir * 0.78;
    final rightEnd = center + axisDir * 0.78;
    final leftPlate = center - axisDir * 0.62;
    final rightPlate = center + axisDir * 0.62;

    for (var i = 0; i < barSlices; i++) {
      final a = Vec3.lerp(leftEnd, rightEnd, i / barSlices);
      final b = Vec3.lerp(leftEnd, rightEnd, (i + 1) / barSlices);
      addLoftedLimb(
        a: a,
        b: b,
        forwardHint: const Vec3(0, 1, 0),
        rings: const [
          _CrossSection(0.0, 0.017, 0.017),
          _CrossSection(1.0, 0.017, 0.017),
        ],
        sides: barSides,
        region: 'prop',
        overrideColor: propColor,
        specStrength: 0.28,
        capStart: i == 0,
        capEnd: i == barSlices - 1,
        subdivide: false,
      );
    }

    for (final platePos in [leftPlate, rightPlate]) {
      addLoftedLimb(
        a: platePos - axisDir * 0.028,
        b: platePos + axisDir * 0.028,
        forwardHint: const Vec3(0, 1, 0),
        rings: const [
          _CrossSection(0.0, 0.20, 0.20),
          _CrossSection(1.0, 0.20, 0.20),
        ],
        sides: plateSides,
        region: 'prop',
        overrideColor: Color.lerp(propColor, primaryColor, 0.45)!,
        specStrength: 0.18,
        subdivide: false,
      );
    }
  }

  void add3dDumbbell(Vec3 handPos) {
    addLoftedLimb(
      a: handPos + const Vec3(-0.08, 0, 0),
      b: handPos + const Vec3(0.08, 0, 0),
      forwardHint: const Vec3(0, 1, 0),
      rings: const [
        _CrossSection(0.0, 0.018, 0.018),
        _CrossSection(1.0, 0.018, 0.018),
      ],
      sides: barSides,
      region: 'prop',
      overrideColor: propColor,
      specStrength: 0.25,
      subdivide: false,
    );
    for (final dx in const [-0.075, 0.075]) {
      addLoftedLimb(
        a: handPos + Vec3(dx - 0.032, 0, 0),
        b: handPos + Vec3(dx + 0.032, 0, 0),
        forwardHint: const Vec3(0, 1, 0),
        rings: const [
          _CrossSection(0.0, 0.064, 0.064),
          _CrossSection(1.0, 0.064, 0.064),
        ],
        sides: 6,
        region: 'prop',
        overrideColor: Color.lerp(propColor, primaryColor, 0.52)!,
        specStrength: 0.18,
        subdivide: false,
      );
    }
  }

  void add3dKettlebell(Vec3 handPos) {
    final bellCenter = handPos + const Vec3(0, -0.10, 0);
    addJointSphere(
      center: bellCenter,
      radius: 0.095,
      region: 'prop',
      overrideColor: Color.lerp(propColor, primaryColor, 0.45)!,
    );
    addPost(
      handPos + const Vec3(-0.06, 0.0, 0),
      handPos + const Vec3(0.06, 0.0, 0),
      0.016,
      propColor,
    );
  }

  switch (spec.prop) {
    case IsoPropType.barbellHands:
    case IsoPropType.flatBenchBarbell:
    case IsoPropType.inclineBenchBarbell:
    case IsoPropType.declineBenchBarbell:
    case IsoPropType.seatedBenchBarbell:
      final mid = Vec3.lerp(skel.leftHand, skel.rightHand, 0.5);
      add3dBarbell(mid, const Vec3(1, 0, 0));
    case IsoPropType.hipThrustBenchBarbell:
      add3dBarbell(skel.pelvis + const Vec3(0, 0.08, 0.04), const Vec3(1, 0, 0));
    case IsoPropType.barbellBack:
      final barCenter = skel.chest + const Vec3(0, 0.05, -0.09);
      add3dBarbell(barCenter, const Vec3(1, 0, 0));
    case IsoPropType.barbellFrontRack:
      final barCenter = skel.chest + const Vec3(0, 0.04, 0.14);
      add3dBarbell(barCenter, const Vec3(1, 0, 0));
    case IsoPropType.dumbbellsBoth:
    case IsoPropType.flatBenchDumbbells:
    case IsoPropType.inclineBenchDumbbells:
    case IsoPropType.declineBenchDumbbells:
    case IsoPropType.seatedBenchDumbbells:
      add3dDumbbell(skel.leftHand);
      add3dDumbbell(skel.rightHand);
    case IsoPropType.dumbbellRightOnly:
      add3dDumbbell(skel.rightHand);
    case IsoPropType.kettlebellBothHands:
      final mid = Vec3.lerp(skel.leftHand, skel.rightHand, 0.5);
      add3dKettlebell(mid);
    case IsoPropType.kettlebellRightOnly:
      add3dKettlebell(skel.rightHand);
    case IsoPropType.medBall:
      final mid = Vec3.lerp(skel.leftHand, skel.rightHand, 0.5);
      addJointSphere(
        center: mid,
        radius: 0.13,
        region: 'prop',
        overrideColor: Color.lerp(propColor, primaryColor, 0.45)!,
      );
    case IsoPropType.none:
    case IsoPropType.seatedBenchNone:
    case IsoPropType.pullupBar:
    case IsoPropType.dipBars:
    case IsoPropType.cableHigh:
    case IsoPropType.cableMid:
    case IsoPropType.cableLow:
    case IsoPropType.plyoBox:
    case IsoPropType.sled:
      break;
  }

  if (tris.isEmpty) {
    return (totalTris: totalTris, visibleTris: 0);
  }

  tris.sort((a, b) => a.depth.compareTo(b.depth));

  final positions = <Offset>[];
  final colors = <Color>[];
  for (final t in tris) {
    positions
      ..add(t.p0)
      ..add(t.p1)
      ..add(t.p2);
    colors
      ..add(t.c0)
      ..add(t.c1)
      ..add(t.c2);
  }

  final vertices = ui.Vertices(
    ui.VertexMode.triangles,
    positions,
    colors: colors,
  );
  canvas.drawVertices(vertices, BlendMode.dst, Paint()..isAntiAlias = true);

  return (totalTris: totalTris, visibleTris: tris.length);
}
