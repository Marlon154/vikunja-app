package io.vikunja.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PositionChannelTest {
    private val all = setOf("fused", "network", "gps", "passive")

    @Test
    fun `the system's mix is asked alone where there is one`() {
        assertEquals(listOf("fused"), PositionProviders.toAsk(all, sdk = 31, fine = true))
        assertEquals(listOf("fused"), PositionProviders.toAsk(all, sdk = 36, fine = false))
    }

    @Test
    fun `else the network and the satellites are asked`() {
        assertEquals(listOf("network", "gps"), PositionProviders.toAsk(all, sdk = 30, fine = true))
        assertEquals(listOf("gps"), PositionProviders.toAsk(setOf("gps"), sdk = 33, fine = false))
    }

    @Test
    fun `before Android 12 the satellites need the precise permission`() {
        assertEquals(listOf("network"), PositionProviders.toAsk(all, sdk = 30, fine = false))
        assertEquals(emptyList<String>(), PositionProviders.toAsk(setOf("gps"), sdk = 30, fine = false))
    }

    @Test
    fun `the first position wins and the later ones are ignored`() {
        val answers = mutableListOf<String?>()
        val first = FirstAnswer<String>(3) { answers += it }

        assertFalse(first.add(null))
        assertTrue(first.add("network"))
        assertFalse(first.add("gps"))
        assertEquals(listOf<String?>("network"), answers)
    }

    @Test
    fun `nothing is the answer only after everyone had none`() {
        val answers = mutableListOf<String?>()
        val first = FirstAnswer<String>(2) { answers += it }

        first.add(null)
        assertTrue(answers.isEmpty())
        first.add(null)
        assertEquals(listOf<String?>(null), answers)
    }

    @Test
    fun `without a provider there is nothing at once`() {
        val answers = mutableListOf<String?>()
        FirstAnswer<String>(0) { answers += it }

        assertEquals(listOf<String?>(null), answers)
    }
}
