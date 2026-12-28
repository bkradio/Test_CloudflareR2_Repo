package com.radiomadhuban.r2demo

import com.ryanheise.audioservice.AudioServiceActivity

// audio_service needs its own activity subclass so the media service and the
// Flutter engine share one engine (background playback).
class MainActivity : AudioServiceActivity()
