package com.opennutritracker.ont.opennutritracker

import androidx.core.content.FileProvider

/** A class of its own, so its manifest entry cannot merge with a plugin's FileProvider. */
class UpdateFileProvider : FileProvider()
