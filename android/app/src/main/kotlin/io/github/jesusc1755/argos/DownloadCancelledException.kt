package io.github.jesusc1755.argos

/** El usuario canceló la descarga (o el sistema la detuvo): corta cualquier etapa en curso. */
class DownloadCancelledException : RuntimeException("Descarga cancelada")
