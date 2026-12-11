#ifndef PLATFORMS_SDL_IO_PIPEAUDIOOUT_H_
#define PLATFORMS_SDL_IO_PIPEAUDIOOUT_H_

#include "io/AudioHost.h"
#include "io/IAudioOut.h"

#include <atomic>
#include <cstdint>
#include <string>
#include <sys/types.h>
#include <thread>

// Streams raw 44100 Hz stereo int16 into the standard input of a player command (--audio-cmd).
// For systems where the sound card belongs to an audio server the static 32-bit binary cannot
// talk to itself: on KNULLI the command is PipeWire's pw-cat. The player's reads pace the render
// thread, so the sound card's clock is the firmware's audio clock, as with a device callback.
class PipeAudioOut : public IAudioOut
{
  public:
    // Default for the frames the pipe may hold (--audio-pipe-frames). Together with the player's own
    // buffer this is the output latency. It must be at least what the player reads in one go, plus
    // room for a render spike (the synth archives have blocks of 5 to 8 ms).
    static constexpr int kDefaultPipeFrames = 6 * AudioHost::kBlockFrames;
    // Blocks left out of the statistics: about one second, while the player starts and the pipe fills.
    static constexpr uint64_t kStartBlocks = 44100 / AudioHost::kBlockFrames;

    PipeAudioOut(AudioHost& host, const char* command, int pipeFrames = kDefaultPipeFrames)
      : host(host), command(command), pipeFrames(pipeFrames)
    {
    }
    ~PipeAudioOut() override { stop(); }

    bool start() override;
    void stop() override;
    void printStats(FILE* to) const override;

  private:
    void run();

    AudioHost& host;
    std::string command;
    int pipeFrames;
    pid_t child = -1;
    int fd = -1;
    std::thread thread;
    std::atomic<bool> stopFlag{ false };
    // Written by the render thread; read after stop().
    uint64_t blocks_ = 0;
    uint32_t lateBlocks_ = 0;    // the pipe was empty again before the next block was ready
    uint32_t maxWriteUs_ = 0;
    bool playerGone_ = false;
};

#endif
