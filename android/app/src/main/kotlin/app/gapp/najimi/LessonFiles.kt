package app.gapp.najimi

import java.io.File
import java.io.InputStream
import java.util.zip.ZipInputStream

/** The catalog names every allowed member and its exact uncompressed length. */
internal object LessonFiles {
    private const val LIMIT = 300_000_000L
    private val referenceName = Regex("""reference/[a-z0-9_-]+\.m4a""")

    fun copyExact(input: InputStream, target: File, bytes: Long, cancelled: () -> Boolean) {
        require(bytes in 1..LIMIT)
        val buffer = ByteArray(65536)
        var total = 0L
        target.outputStream().buffered().use { out ->
            while (true) {
                check(!cancelled())
                val count = input.read(buffer)
                if (count == -1) break
                total += count
                require(total <= bytes)
                out.write(buffer, 0, count)
            }
        }
        require(total == bytes)
    }

    fun unpack(archive: File, destination: File, files: Map<String, Number>, cancelled: () -> Boolean) {
        require(files.size in 1..1000 && files.containsKey("lesson.m4a"))
        require(files.values.all { it.toLong() in 1..LIMIT })
        require(files.values.sumOf { it.toLong() } <= LIMIT)
        check(destination.isDirectory && destination.listFiles()?.isEmpty() == true)
        val root = destination.canonicalPath + "/"
        val seen = mutableSetOf<String>()
        ZipInputStream(archive.inputStream().buffered()).use { zip ->
            while (true) {
                val entry = zip.nextEntry ?: break
                val name = entry.name
                require(name == "lesson.m4a" || name == "reference.json" || referenceName.matches(name))
                val size = files[name]?.toLong() ?: error("Unexpected archive entry")
                require(!entry.isDirectory && seen.add(name))
                val target = File(destination, name).canonicalFile
                require(target.path.startsWith(root))
                target.parentFile!!.mkdirs()
                copyExact(zip, target, size, cancelled)
                zip.closeEntry()
            }
        }
        require(seen == files.keys)
    }
}
