package com.umardahiru.calculator

import android.app.Activity
import android.os.Bundle
import android.graphics.Color
import android.graphics.Typeface
import android.view.Gravity
import android.view.View
import android.widget.Button
import android.widget.GridLayout
import android.widget.LinearLayout
import android.widget.TextView
import java.math.BigDecimal
import java.math.MathContext

class MainActivity : Activity() {
    private lateinit var expressionView: TextView
    private lateinit var resultView: TextView
    private var expression = ""
    private var justEvaluated = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.statusBarColor = Color.rgb(13, 18, 32)
        window.navigationBarColor = Color.rgb(13, 18, 32)
        window.decorView.systemUiVisibility = 0

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(20), dp(28), dp(20), dp(18))
            setBackgroundColor(Color.rgb(13, 18, 32))
        }

        val brand = TextView(this).apply {
            text = "CALCULATOR"
            textSize = 14f
            letterSpacing = 0.18f
            setTextColor(Color.rgb(150, 164, 190))
            typeface = Typeface.DEFAULT_BOLD
        }
        root.addView(brand)

        val display = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.BOTTOM or Gravity.END
            setPadding(0, dp(24), 0, dp(28))
            layoutParams = LinearLayout.LayoutParams(-1, 0, 1f)
        }
        expressionView = TextView(this).apply {
            textSize = 25f
            gravity = Gravity.END
            setTextColor(Color.rgb(160, 174, 198))
            maxLines = 2
        }
        resultView = TextView(this).apply {
            text = "0"
            textSize = 52f
            gravity = Gravity.END
            setTextColor(Color.WHITE)
            typeface = Typeface.create("sans-serif", Typeface.NORMAL)
            maxLines = 1
        }
        display.addView(expressionView)
        display.addView(resultView)
        root.addView(display)

        val keys = arrayOf(
            arrayOf("AC", "DEL", "%", "÷"),
            arrayOf("7", "8", "9", "×"),
            arrayOf("4", "5", "6", "−"),
            arrayOf("1", "2", "3", "+"),
            arrayOf("±", "0", ".", "=")
        )
        val grid = GridLayout(this).apply {
            columnCount = 4
            rowCount = 5
            useDefaultMargins = false
        }
        keys.forEachIndexed { row, values ->
            values.forEachIndexed { col, label ->
                val button = Button(this).apply {
                    text = label
                    textSize = if (label.length > 2) 15f else 22f
                    isAllCaps = false
                    typeface = Typeface.DEFAULT_BOLD
                    setTextColor(
                        if (label == "=") Color.WHITE
                        else if (label in listOf("÷", "×", "−", "+", "%")) Color.rgb(115, 169, 255)
                        else if (label == "AC" || label == "DEL" || label == "±") Color.rgb(255, 177, 105)
                        else Color.WHITE
                    )
                    background = android.graphics.drawable.GradientDrawable().apply {
                        cornerRadius = dp(18).toFloat()
                        setColor(
                            if (label == "=") Color.rgb(54, 120, 240)
                            else if (label in listOf("÷", "×", "−", "+", "%")) Color.rgb(29, 43, 67)
                            else Color.rgb(25, 33, 51)
                        )
                    }
                    setOnClickListener { onKey(label) }
                    layoutParams = GridLayout.LayoutParams(
                        GridLayout.spec(row, 1, 1f),
                        GridLayout.spec(col, 1, 1f)
                    ).apply {
                        width = 0
                        height = dp(66)
                        setMargins(dp(5), dp(5), dp(5), dp(5))
                    }
                }
                grid.addView(button)
            }
        }
        root.addView(grid)
        setContentView(root)
    }

    private fun onKey(key: String) {
        when (key) {
            "AC" -> { expression = ""; justEvaluated = false; resultView.text = "0" }
            "DEL" -> { if (expression.isNotEmpty()) expression = expression.dropLast(1); justEvaluated = false }
            "=" -> {
                val answer = calculate(expression)
                if (answer != null) {
                    expressionView.text = expression.replace("*", "×").replace("/", "÷")
                    resultView.text = format(answer)
                    expression = format(answer)
                    justEvaluated = true
                    return
                } else {
                    resultView.text = "Error"
                    justEvaluated = true
                    return
                }
            }
            "±" -> {
                val value = calculate(expression)
                if (value != null) expression = format(value.negate())
            }
            "%" -> {
                val value = calculate(expression)
                if (value != null) expression = format(value.divide(BigDecimal(100), MathContext.DECIMAL64))
            }
            else -> {
                if (justEvaluated && key.firstOrNull()?.isDigit() == true) expression = ""
                justEvaluated = false
                val token = when (key) { "÷" -> "/"; "×" -> "*"; "−" -> "-"; else -> key }
                if (token == "." && currentNumber().contains(".")) return
                if (token in listOf("+", "-", "*", "/")) {
                    if (expression.isEmpty() && token != "-") return
                    if (expression.lastOrNull()?.let { it in "+-*/" } == true) {
                        expression = expression.dropLast(1)
                    }
                }
                expression += token
            }
        }
        expressionView.text = expression.replace("*", "×").replace("/", "÷").replace("-", "−")
        if (expression.isEmpty()) resultView.text = "0"
        else calculate(expression)?.let { resultView.text = format(it) }
    }

    private fun currentNumber(): String = expression.takeLastWhile { it.isDigit() || it == '.' }

    private fun calculate(input: String): BigDecimal? {
        if (input.isBlank()) return null
        return try {
            val parser = ExpressionParser(input)
            parser.parse()
        } catch (_: Exception) { null }
    }

    private fun format(value: BigDecimal): String =
        value.stripTrailingZeros().toPlainString().take(16).ifEmpty { "0" }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private class ExpressionParser(private val source: String) {
        private var pos = 0
        fun parse(): BigDecimal {
            val value = expression()
            if (pos != source.length) throw IllegalArgumentException()
            return value
        }
        private fun expression(): BigDecimal {
            var value = term()
            while (pos < source.length && source[pos] in "+-") {
                val op = source[pos++]
                val rhs = term()
                value = if (op == '+') value.add(rhs) else value.subtract(rhs)
            }
            return value
        }
        private fun term(): BigDecimal {
            var value = factor()
            while (pos < source.length && source[pos] in "*/") {
                val op = source[pos++]
                val rhs = factor()
                value = if (op == '*') value.multiply(rhs) else value.divide(rhs, MathContext.DECIMAL64)
            }
            return value
        }
        private fun factor(): BigDecimal {
            if (pos < source.length && source[pos] == '-') { pos++; return factor().negate() }
            val start = pos
            var dots = 0
            while (pos < source.length && (source[pos].isDigit() || source[pos] == '.')) {
                if (source[pos] == '.') dots++
                if (dots > 1) throw IllegalArgumentException()
                pos++
            }
            if (start == pos || source.substring(start, pos) == ".") throw IllegalArgumentException()
            return BigDecimal(source.substring(start, pos))
        }
    }
}
