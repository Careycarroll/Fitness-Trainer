package com.careycarroll.fitnesstrainer.ui.catalog

import android.content.Context
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlin.math.PI
import kotlin.math.acos
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

private const val RAD = (PI / 180.0).toFloat()
private const val DEG = (180.0 / PI).toFloat()

private const val LEN_TORSO = 52f
private const val LEN_HEAD = 14f
private const val LEN_THIGH = 41f
private const val LEN_SHIN = 41f
private const val LEN_FOOT = 13f
private const val LEN_U_ARM = 26f
private const val LEN_F_ARM = 24f

@Serializable
data class AnimKeyframe(
    val facing: Int = 1,
    val hipX: Float = 150f,
    val hipY: Float = 175f,
    val torso: Float = -90f,
    val head: Float = -90f,
    val thighF: Float = 90f,
    val shinF: Float = 90f,
    val footF: Float = 0f,
    val thighB: Float = 90f,
    val shinB: Float = 90f,
    val footB: Float = 0f,
    val uArmF: Float = 90f,
    val fArmF: Float = 90f,
    val uArmB: Float = 90f,
    val fArmB: Float = 90f
)

@Serializable
data class AnimSpec(
    val prop: String = "none",
    val anchor: String = "free",
    val duration: Int = 3000,
    val keyframes: List<AnimKeyframe> = emptyList()
)

@Serializable
private data class AnimationsFile(
    val families: Map<String, AnimSpec> = emptyMap(),
    val exercises: Map<String, AnimSpec> = emptyMap()
)

private object AnimAssetCache {
    private val json = Json { ignoreUnknownKeys = true }
    @Volatile private var animFile: AnimationsFile? = null
    @Volatile private var familyByExId: Map<String, String>? = null

    suspend fun lookup(context: Context, exerciseId: String, pattern: String?): AnimSpec? = withContext(Dispatchers.IO) {
        val af = animFile ?: runCatching {
            val raw = context.assets.open("data/animations.json").bufferedReader().use { it.readText() }
            json.decodeFromString<AnimationsFile>(raw)
        }.getOrDefault(AnimationsFile()).also { animFile = it }

        val famMap = familyByExId ?: runCatching {
            val raw = context.assets.open("data/exercises.seed.json").bufferedReader().use { it.readText() }
            val arr = json.parseToJsonElement(raw).jsonObject["exercises"]?.jsonArray
            buildMap {
                arr?.forEach { el ->
                    val obj = el.jsonObject
                    val id = obj["id"]?.jsonPrimitive?.content ?: return@forEach
                    val fam = obj["exerciseFamily"]?.jsonPrimitive?.content ?: return@forEach
                    put(id, fam)
                }
            }
        }.getOrDefault(emptyMap()).also { familyByExId = it }

        af.exercises[exerciseId]
            ?: famMap[exerciseId]?.let { af.families[it] }
            ?: pattern?.let { af.families[it] }
    }
}

@Composable
fun ExerciseAnimationCard(
    exerciseId: String,
    pattern: String?,
    primaryMuscles: List<String>,
    modifier: Modifier = Modifier
) {
    val context = LocalContext.current
    var spec by remember(exerciseId) { mutableStateOf<AnimSpec?>(null) }

    LaunchedEffect(exerciseId) {
        spec = AnimAssetCache.lookup(context, exerciseId, pattern)
    }

    val activeSpec = spec?.takeIf { it.keyframes.isNotEmpty() } ?: return
    val durationMs = activeSpec.duration.coerceAtLeast(800)
    val transition = rememberInfiniteTransition(label = "exercise_anim_$exerciseId")
    val t by transition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = durationMs, easing = LinearEasing),
            repeatMode = RepeatMode.Restart
        ),
        label = "pose_t"
    )

    val muscleColor = MaterialTheme.colorScheme.primary
    val floorColor = MaterialTheme.colorScheme.outline

    Card(
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surface),
        border = BorderStroke(1.dp, MaterialTheme.colorScheme.outline),
        modifier = modifier.fillMaxWidth()
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(8.dp),
            contentAlignment = Alignment.Center
        ) {
            Canvas(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(190.dp)
            ) {
                val pose = samplePose(activeSpec, t)
                val scale = min(size.width / 300f, size.height / 280f)
                val ox = (size.width - 300f * scale) / 2f
                val oy = (size.height - 280f * scale) / 2f
                drawHumanoid(pose, activeSpec.prop, primaryMuscles, muscleColor, floorColor, ox, oy, scale)
            }
        }
    }
}

private fun lerp(a: Float, b: Float, t: Float): Float = a + (b - a) * t

private fun unwrapAngle(ref: Float, ang: Float): Float =
    ref + (((((ang - ref) % 360f) + 540f) % 360f) - 180f)

private fun catmull(p0: Float, p1: Float, p2: Float, p3: Float, u: Float): Float {
    val u2 = u * u
    val u3 = u2 * u
    return 0.5f * (
        (2f * p1) +
            (-p0 + p2) * u +
            (2f * p0 - 5f * p1 + 4f * p2 - p3) * u2 +
            (-p0 + 3f * p1 - 3f * p2 + p3) * u3
        )
}

private fun stepFrom(x: Float, y: Float, deg: Float, len: Float): Offset =
    Offset(x + cos(deg * RAD) * len, y + sin(deg * RAD) * len)

private data class Joints(
    val hip: Offset, val sh: Offset, val head: Offset,
    val kneeB: Offset, val ankleB: Offset, val footB: Offset,
    val kneeF: Offset, val ankleF: Offset, val footF: Offset,
    val elbowB: Offset, val handB: Offset,
    val elbowF: Offset, val handF: Offset
)

private fun jointsOf(s: AnimKeyframe): Joints {
    val hip = Offset(s.hipX, s.hipY)
    val sh = stepFrom(hip.x, hip.y, s.torso, LEN_TORSO)
    val head = stepFrom(sh.x, sh.y, s.head, LEN_HEAD)
    val kneeB = stepFrom(hip.x, hip.y, s.thighB, LEN_THIGH)
    val ankleB = stepFrom(kneeB.x, kneeB.y, s.shinB, LEN_SHIN)
    val footB = stepFrom(ankleB.x, ankleB.y, s.footB, LEN_FOOT)
    val kneeF = stepFrom(hip.x, hip.y, s.thighF, LEN_THIGH)
    val ankleF = stepFrom(kneeF.x, kneeF.y, s.shinF, LEN_SHIN)
    val footF = stepFrom(ankleF.x, ankleF.y, s.footF, LEN_FOOT)
    val elbowB = stepFrom(sh.x, sh.y, s.uArmB, LEN_U_ARM)
    val handB = stepFrom(elbowB.x, elbowB.y, s.fArmB, LEN_F_ARM)
    val elbowF = stepFrom(sh.x, sh.y, s.uArmF, LEN_U_ARM)
    val handF = stepFrom(elbowF.x, elbowF.y, s.fArmF, LEN_F_ARM)
    return Joints(hip, sh, head, kneeB, ankleB, footB, kneeF, ankleF, footF, elbowB, handB, elbowF, handF)
}

private fun solveTwoBoneIK(
    rootX: Float, rootY: Float, targetX: Float, targetY: Float,
    l1: Float, l2: Float, bendSign: Int
): Pair<Float, Float> {
    var dx = targetX - rootX
    var dy = targetY - rootY
    val maxReach = l1 + l2 - 0.5f
    val minReach = kotlin.math.abs(l1 - l2) + 0.5f
    var d = hypot(dx, dy)
    if (d < minReach) d = minReach
    if (d > maxReach) {
        dx = (dx / d) * maxReach
        dy = (dy / d) * maxReach
        d = maxReach
    }
    val base = atan2(dy, dx)
    val cosA = max(-1f, min(1f, (l1 * l1 + d * d - l2 * l2) / (2f * l1 * d)))
    val a1 = base - bendSign * acos(cosA)
    val midX = rootX + cos(a1) * l1
    val midY = rootY + sin(a1) * l1
    val a2 = atan2((rootY + dy) - midY, (rootX + dx) - midX)
    return (a1 * DEG) to (a2 * DEG)
}

private fun samplePose(spec: AnimSpec, t: Float): AnimKeyframe {
    val kfs = spec.keyframes
    val n = kfs.size
    if (n == 1) return kfs[0]
    val segFloat = t * n
    val i = segFloat.toInt() % n
    val prev = (i - 1 + n) % n
    val next = (i + 1) % n
    val next2 = (i + 2) % n
    val u = segFloat - segFloat.toInt()
    val a0 = kfs[prev]
    val a = kfs[i]
    val b = kfs[next]
    val b2 = kfs[next2]

    fun ang(f0: Float, f1: Float, f2: Float, f3: Float): Float {
        val p0 = unwrapAngle(f1, f0)
        val p2 = unwrapAngle(f1, f2)
        val p3 = unwrapAngle(p2, f3)
        return catmull(p0, f1, p2, p3, u)
    }

    var pose = AnimKeyframe(
        facing = a.facing,
        hipX = catmull(a0.hipX, a.hipX, b.hipX, b2.hipX, u),
        hipY = catmull(a0.hipY, a.hipY, b.hipY, b2.hipY, u),
        torso = ang(a0.torso, a.torso, b.torso, b2.torso),
        head = ang(a0.head, a.head, b.head, b2.head),
        thighF = ang(a0.thighF, a.thighF, b.thighF, b2.thighF),
        shinF = ang(a0.shinF, a.shinF, b.shinF, b2.shinF),
        footF = ang(a0.footF, a.footF, b.footF, b2.footF),
        thighB = ang(a0.thighB, a.thighB, b.thighB, b2.thighB),
        shinB = ang(a0.shinB, a.shinB, b.shinB, b2.shinB),
        footB = ang(a0.footB, a.footB, b.footB, b2.footB),
        uArmF = ang(a0.uArmF, a.uArmF, b.uArmF, b2.uArmF),
        fArmF = ang(a0.fArmF, a.fArmF, b.fArmF, b2.fArmF),
        uArmB = ang(a0.uArmB, a.uArmB, b.uArmB, b2.uArmB),
        fArmB = ang(a0.fArmB, a.fArmB, b.fArmB, b2.fArmB)
    )

    if (spec.anchor == "feet") {
        val baseAnkle = jointsOf(kfs[0]).ankleF
        val maxReach = LEN_THIGH + LEN_SHIN - 0.5f
        var hipX = pose.hipX
        var hipY = pose.hipY
        val dx = hipX - baseAnkle.x
        val dy = hipY - baseAnkle.y
        val d = hypot(dx, dy)
        if (d > maxReach) {
            hipX = baseAnkle.x + (dx / d) * maxReach
            hipY = baseAnkle.y + (dy / d) * maxReach
        }
        val (a1, a2) = solveTwoBoneIK(hipX, hipY, baseAnkle.x, baseAnkle.y, LEN_THIGH, LEN_SHIN, pose.facing)
        pose = pose.copy(hipX = hipX, hipY = hipY, thighF = a1, shinF = a2, thighB = a1, shinB = a2)
    }
    return pose
}

private fun DrawScope.drawCapsule(
    p1: Offset, r1: Float, p2: Offset, r2: Float, color: Color,
    ox: Float, oy: Float, sc: Float
) {
    val x1 = ox + p1.x * sc
    val y1 = oy + p1.y * sc
    val x2 = ox + p2.x * sc
    val y2 = oy + p2.y * sc
    val a = atan2(y2 - y1, x2 - x1)
    val nx = cos(a + (PI / 2).toFloat())
    val ny = sin(a + (PI / 2).toFloat())
    val rr1 = r1 * sc
    val rr2 = r2 * sc
    val path = Path().apply {
        moveTo(x1 + nx * rr1, y1 + ny * rr1)
        lineTo(x2 + nx * rr2, y2 + ny * rr2)
        lineTo(x2 - nx * rr2, y2 - ny * rr2)
        lineTo(x1 - nx * rr1, y1 - ny * rr1)
        close()
    }
    drawPath(path, color = color)
    drawCircle(color = color, radius = rr1, center = Offset(x1, y1))
    drawCircle(color = color, radius = rr2, center = Offset(x2, y2))
}

private fun DrawScope.drawDot(p: Offset, r: Float, color: Color, ox: Float, oy: Float, sc: Float) {
    drawCircle(color = color, radius = r * sc, center = Offset(ox + p.x * sc, oy + p.y * sc))
}

private fun DrawScope.drawHumanoid(
    s: AnimKeyframe,
    prop: String,
    muscles: List<String>,
    muscleColor: Color,
    floorColor: Color,
    ox: Float,
    oy: Float,
    sc: Float
) {
    val skin = Color(0xFFD29B72)
    val skinBack = Color(0xFFA5714C)
    val top = Color(0xFF3B82F6)
    val topBack = Color(0xFF1D4ED8)
    val bottom = Color(0xFF334155)
    val bottomBack = Color(0xFF1E293B)
    val shoe = Color(0xFF475569)
    val shoeBack = Color(0xFF1E293B)
    val hair = Color(0xFF2D2016)
    val gear = Color(0xFF94A3B8)
    val gearDark = Color(0xFF475569)
    val bench = Color(0xFF9A3412)
    val benchPad = Color(0xFF334155)
    val mat = Color(0xFF14B8A6)

    val facing = s.facing
    val j = jointsOf(s)

    drawLine(
        color = floorColor,
        start = Offset(ox + 20f * sc, oy + 260f * sc),
        end = Offset(ox + 280f * sc, oy + 260f * sc),
        strokeWidth = 2f * sc
    )

    when (prop) {
        "mat" -> {
            drawRect(mat.copy(alpha = 0.27f), Offset(ox + 36f * sc, oy + 254f * sc), Size(228f * sc, 6f * sc))
            drawRect(mat, Offset(ox + 36f * sc, oy + 258f * sc), Size(228f * sc, 3f * sc))
        }
        "bench" -> {
            drawRect(bench, Offset(ox + 84f * sc, oy + 226f * sc), Size(6f * sc, 34f * sc))
            drawRect(bench, Offset(ox + 184f * sc, oy + 226f * sc), Size(6f * sc, 34f * sc))
            drawRoundRect(
                benchPad,
                Offset(ox + 72f * sc, oy + 214f * sc),
                Size(130f * sc, 13f * sc),
                CornerRadius(4f * sc, 4f * sc)
            )
        }
        "pullup_bar" -> {
            drawRect(gearDark, Offset(ox + 40f * sc, oy + 38f * sc), Size(220f * sc, 5f * sc))
        }
    }

    // Far limbs
    drawCapsule(j.sh, 5.6f, j.elbowB, 4.4f, topBack, ox, oy, sc)
    drawCapsule(j.elbowB, 4.2f, j.handB, 3.3f, skinBack, ox, oy, sc)
    drawDot(j.handB, 3.5f, skinBack, ox, oy, sc)
    drawCapsule(j.hip, 8.2f, j.kneeB, 5.8f, bottomBack, ox, oy, sc)
    drawCapsule(j.kneeB, 5.5f, j.ankleB, 3.8f, skinBack, ox, oy, sc)
    drawCapsule(j.ankleB, 4.0f, j.footB, 3.4f, shoeBack, ox, oy, sc)

    // Torso & pelvis
    drawCapsule(j.hip, 9.2f, j.sh, 11.0f, top, ox, oy, sc)
    drawDot(j.hip, 8.8f, bottom, ox, oy, sc)

    if ("lats" in muscles || "upper_back" in muscles) {
        val l1 = stepFrom(j.sh.x, j.sh.y, s.torso + 180f, 10f)
        val l2 = stepFrom(j.hip.x, j.hip.y, s.torso, 18f)
        drawCapsule(Offset(l1.x - facing * 3.5f, l1.y), 5.8f, Offset(l2.x - facing * 2.5f, l2.y), 4.5f, muscleColor, ox, oy, sc)
    }
    if ("chest" in muscles) {
        val c1 = stepFrom(j.sh.x, j.sh.y, s.torso + 180f, 14f)
        drawDot(Offset(c1.x + facing * 4f, c1.y), 6.2f, muscleColor, ox, oy, sc)
    }
    if ("abs" in muscles || "core" in muscles) {
        val a1 = stepFrom(j.hip.x, j.hip.y, s.torso, 16f)
        val a2 = stepFrom(j.hip.x, j.hip.y, s.torso, 32f)
        drawCapsule(Offset(a1.x + facing * 3f, a1.y), 4.2f, Offset(a2.x + facing * 3f, a2.y), 4.2f, muscleColor, ox, oy, sc)
    }
    if ("erectors" in muscles || "lower_back" in muscles) {
        val s1 = stepFrom(j.sh.x, j.sh.y, s.torso + 180f, 10f)
        val s2 = stepFrom(j.hip.x, j.hip.y, s.torso, 10f)
        drawCapsule(Offset(s1.x - facing * 5f, s1.y), 3.8f, Offset(s2.x - facing * 4f, s2.y), 3.8f, muscleColor, ox, oy, sc)
    }

    // Head
    drawCapsule(j.sh, 4.5f, j.head, 4.5f, skin, ox, oy, sc)
    drawDot(j.head, 10.5f, skin, ox, oy, sc)
    val nose = stepFrom(j.head.x, j.head.y, s.head + facing * 82f, 10.8f)
    drawDot(nose, 2.2f, skin, ox, oy, sc)
    drawArc(
        color = hair,
        startAngle = s.head - 165f * facing,
        sweepAngle = 150f * facing,
        useCenter = true,
        topLeft = Offset(ox + (j.head.x - 10.8f) * sc, oy + (j.head.y - 10.8f) * sc),
        size = Size(21.6f * sc, 21.6f * sc)
    )

    // Near leg
    drawCapsule(j.hip, 8.6f, j.kneeF, 6.0f, bottom, ox, oy, sc)
    if ("glutes" in muscles) {
        drawDot(Offset(j.hip.x - facing * 4f, j.hip.y + 1f), 6.2f, muscleColor, ox, oy, sc)
    }
    if ("quads" in muscles) {
        val midQ = Offset(lerp(j.hip.x, j.kneeF.x, 0.5f), lerp(j.hip.y, j.kneeF.y, 0.5f))
        drawCapsule(Offset(j.hip.x + facing * 1.5f, j.hip.y + 1.5f), 4.8f, Offset(midQ.x + facing * 2.5f, midQ.y), 4.0f, muscleColor, ox, oy, sc)
    }
    if ("hamstrings" in muscles) {
        val midH = Offset(lerp(j.hip.x, j.kneeF.x, 0.5f), lerp(j.hip.y, j.kneeF.y, 0.5f))
        drawCapsule(Offset(j.hip.x - facing * 2.5f, j.hip.y + 1.5f), 4.5f, Offset(midH.x - facing * 2.5f, midH.y), 3.8f, muscleColor, ox, oy, sc)
    }
    drawCapsule(j.kneeF, 5.8f, j.ankleF, 4.0f, skin, ox, oy, sc)
    if ("calves" in muscles) {
        val midC = Offset(lerp(j.kneeF.x, j.ankleF.x, 0.35f), lerp(j.kneeF.y, j.ankleF.y, 0.35f))
        drawDot(Offset(midC.x - facing * 2f, midC.y), 4.2f, muscleColor, ox, oy, sc)
    }
    drawCapsule(j.ankleF, 4.2f, j.footF, 3.6f, shoe, ox, oy, sc)

    if (prop == "barbell") {
        val bp = Offset(j.sh.x - 2f * facing, j.sh.y - 4f)
        drawDot(bp, 17f, gearDark, ox, oy, sc)
        drawDot(bp, 14f, gear, ox, oy, sc)
        drawDot(bp, 3.5f, gearDark, ox, oy, sc)
    } else if (prop == "barbell_hand") {
        drawDot(j.handF, 16f, gearDark, ox, oy, sc)
        drawDot(j.handF, 13f, gear, ox, oy, sc)
        drawDot(j.handF, 3.2f, gearDark, ox, oy, sc)
    }

    // Near arm
    drawCapsule(j.sh, 6.0f, j.elbowF, 4.6f, top, ox, oy, sc)
    if ("front_delts" in muscles || "side_delts" in muscles || "rear_delts" in muscles) {
        drawDot(j.sh, 5.2f, muscleColor, ox, oy, sc)
    }
    if ("biceps" in muscles || "triceps" in muscles) {
        val midA = Offset(lerp(j.sh.x, j.elbowF.x, 0.5f), lerp(j.sh.y, j.elbowF.y, 0.5f))
        drawDot(midA, 4.0f, muscleColor, ox, oy, sc)
    }
    drawCapsule(j.elbowF, 4.4f, j.handF, 3.4f, skin, ox, oy, sc)
    drawDot(j.handF, 3.6f, skin, ox, oy, sc)

    if (prop == "dumbbell" || prop == "bench") {
        val hx = j.handF.x
        val hy = j.handF.y
        drawRect(gear, Offset(ox + (hx - 11f) * sc, oy + (hy - 2.5f) * sc), Size(22f * sc, 5f * sc))
        drawRoundRect(gearDark, Offset(ox + (hx - 14f) * sc, oy + (hy - 8f) * sc), Size(6f * sc, 16f * sc), CornerRadius(2f * sc, 2f * sc))
        drawRoundRect(gearDark, Offset(ox + (hx + 8f) * sc, oy + (hy - 8f) * sc), Size(6f * sc, 16f * sc), CornerRadius(2f * sc, 2f * sc))
    } else if (prop == "kettlebell") {
        val hx = j.handF.x
        val hy = j.handF.y
        drawArc(
            color = gear,
            startAngle = 180f,
            sweepAngle = 180f,
            useCenter = false,
            topLeft = Offset(ox + (hx - 5f) * sc, oy + (hy - 1f) * sc),
            size = Size(10f * sc, 10f * sc),
            style = Stroke(width = 2.5f * sc)
        )
        drawDot(Offset(hx, hy + 11f), 7.5f, gearDark, ox, oy, sc)
    }
}
