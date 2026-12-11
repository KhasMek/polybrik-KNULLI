#include "io/PipeAudioOut.h"

#include <cerrno>
#include <chrono>
#include <csignal>
#include <cstring>
#include <fcntl.h>
#include <pthread.h>
#include <sched.h>
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <unistd.h>

bool PipeAudioOut::start()
{
    int p[2];
    if (pipe(p) != 0)
    {
        perror("audio pipe");
        return false;
    }
    signal(SIGPIPE, SIG_IGN);   // a player that dies shows up as EPIPE on write, not as a signal
    child = fork();
    if (child < 0)
    {
        perror("audio fork");
        close(p[0]);
        close(p[1]);
        return false;
    }
    if (child == 0)
    {
        dup2(p[0], 0);
        close(p[0]);
        close(p[1]);
        setpgid(0, 0);   // its own group, so stop() can end the shell and the player together
        execl("/bin/sh", "sh", "-c", command.c_str(), (char*)nullptr);
        _exit(127);
    }
    close(p[0]);
    fd = p[1];
    fcntl(fd, F_SETFD, FD_CLOEXEC);
#ifdef F_SETPIPE_SZ
    // The kernel's pipe cannot be smaller than a page (1024 frames), so the fill limit is kept by
    // run() itself; the kernel size only has to be large enough. The default 64 KiB would be 370 ms.
    if (fcntl(fd, F_SETPIPE_SZ, pipeFrames * 4) < 0)
        perror("audio pipe size");
    fprintf(stderr, "audio out: pipe limited to %d frames (kernel pipe %d bytes) to: %s\n", pipeFrames,
            fcntl(fd, F_GETPIPE_SZ), command.c_str());
#endif
    stopFlag = false;
    thread = std::thread(&PipeAudioOut::run, this);
    return true;
}

void PipeAudioOut::run()
{
    using Clock = std::chrono::steady_clock;
    // Real-time priority below PipeWire's own threads, as SDL gives its audio thread. Without it the
    // display and file work of the main thread can delay a block.
    sched_param sp{};
    sp.sched_priority = 40;
    const int rt = pthread_setschedparam(pthread_self(), SCHED_FIFO, &sp);
    fprintf(stderr, "audio out: render thread %s\n", rt == 0 ? "real-time (SCHED_FIFO 40)" : "normal priority (real-time refused)");
    int16_t block[2 * AudioHost::kBlockFrames];
    const int limitBytes = pipeFrames * 4 - (int)sizeof(block);
    while (!stopFlag.load())
    {
        host.renderBlock(block);
#ifdef FIONREAD
        // An empty pipe after the first blocks means the player caught up with us: it had nothing to read.
        int queued = 0;
        if (ioctl(fd, FIONREAD, &queued) == 0 && queued == 0 && blocks_ > kStartBlocks)
            lateBlocks_++;
        // Hold the block back until it fits under the fill limit: this, not the kernel pipe, is the buffer.
        while (queued > limitBytes && !stopFlag.load())
        {
            usleep(300);
            if (ioctl(fd, FIONREAD, &queued) != 0)
                break;
        }
#endif
        const Clock::time_point t0 = Clock::now();
        const char* at = reinterpret_cast<const char*>(block);
        size_t left = sizeof(block);
        while (left > 0)
        {
            const ssize_t n = write(fd, at, left);
            if (n < 0 && errno == EINTR)
                continue;
            if (n <= 0)
            {
                if (stopFlag.load())
                    return;   // stop() ended the player to unblock this write
                playerGone_ = true;
                const int err = errno;
                int st = 0;
                usleep(100000);   // let the player finish dying so its status can be read
                const bool reaped = waitpid(child, &st, WNOHANG) == child;
                fprintf(stderr, "audio out: player stopped reading (%s); no sound from here on. player: ", strerror(err));
                if (!reaped)
                    fprintf(stderr, "still running\n");
                else if (WIFSIGNALED(st))
                    fprintf(stderr, "killed by signal %d\n", WTERMSIG(st));
                else
                    fprintf(stderr, "exit status %d\n", WEXITSTATUS(st));
                if (reaped)
                    child = -1;
                return;
            }
            at += n;
            left -= (size_t)n;
        }
        const uint32_t us =
          (uint32_t)std::chrono::duration_cast<std::chrono::microseconds>(Clock::now() - t0).count();
        blocks_++;
        if (blocks_ > kStartBlocks && us > maxWriteUs_)   // the first writes wait for the player to start
            maxWriteUs_ = us;
    }
}

void PipeAudioOut::stop()
{
    if (fd < 0)
        return;
    stopFlag = true;
    // End the player first: a render thread blocked in write() then returns with EPIPE.
    if (child > 0)
        kill(-child, SIGTERM);
    if (thread.joinable())
        thread.join();
    close(fd);
    fd = -1;
    if (child > 0)
        waitpid(child, nullptr, 0);
    child = -1;
}

void PipeAudioOut::printStats(FILE* to) const
{
    fprintf(to, "audio out: pipe, %llu blocks, %u blocks into an empty pipe, max write wait %u us (both after the first second)%s\n",
            (unsigned long long)blocks_, lateBlocks_, maxWriteUs_, playerGone_ ? ", player stopped early" : "");
}
