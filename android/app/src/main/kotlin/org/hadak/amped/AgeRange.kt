package org.hadak.amped

import android.app.Activity
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsException
import com.google.android.play.agesignals.AgeSignalsManager
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.model.AgeSignalsErrorCode
import com.google.android.play.agesignals.model.AgeSignalsStatus
import io.flutter.plugin.common.MethodChannel

// The user's age range from Google's Play Age Signals API, for the `ageRange`
// call on the `amped/device` channel. Google's terms allow using it only for
// age-appropriate content: it must not be stored, logged or sent anywhere.
//
// The reply is a `status` of `shared` (with the inclusive `lower` and `upper`
// ages the range has), `declined`, `unverified`, `unavailable`, or `error`
// when asking again might work.
fun requestAgeRange(activity: Activity, result: MethodChannel.Result) {
    fun reply(status: String) = result.success(mapOf("status" to status))
    fun fail(error: Exception) {
        val code = (error as? AgeSignalsException)?.errorCode
        reply(if (code in TRANSIENT_ERRORS) "error" else "unavailable")
    }

    fun check(manager: AgeSignalsManager) {
        manager.checkAgeSignals(AgeSignalsRequest.builder().build())
            .addOnSuccessListener { signals ->
                result.success(
                    mapOf(
                        "status" to "shared",
                        "lower" to signals.ageLower(),
                        "upper" to signals.ageUpper(),
                    ),
                )
            }
            .addOnFailureListener(::fail)
    }

    try {
        val manager = AgeSignalsManagerFactory.create(activity.applicationContext)
        manager
            .requestAgeSignalsAccess(
                AgeSignalsAccessRequest.builder().setActivity(activity).build(),
            )
            .addOnSuccessListener { access ->
                when (access.ageSignalsStatus()) {
                    AgeSignalsStatus.SHARED -> check(manager)
                    AgeSignalsStatus.NOT_SHARED -> reply("declined")
                    AgeSignalsStatus.VERIFICATION_REQUIRED -> reply("unverified")
                    else -> reply("unavailable")
                }
            }
            .addOnFailureListener(::fail)
    } catch (error: Exception) {
        fail(error)
    }
}

private val TRANSIENT_ERRORS =
    setOf(
        AgeSignalsErrorCode.NETWORK_ERROR,
        AgeSignalsErrorCode.CANNOT_BIND_TO_SERVICE,
        AgeSignalsErrorCode.CLIENT_TRANSIENT_ERROR,
        AgeSignalsErrorCode.INTERNAL_ERROR,
    )
