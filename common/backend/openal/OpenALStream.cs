// AI-created

using System.Runtime.InteropServices;
using OpenALSource = global::OpenAL.managed.ALSource;

namespace vaudio_godot_mono_openal;

sealed unsafe class OpenALStream : VAStream
{
    readonly VAStreamQueue queue;

    // The function pointer only stays valid while this delegate is alive, so keeping the delegate is enough. OpenAL stops calling it once the voice deletes the source and buffer, which VAStreamSource always does before dropping the stream
    readonly AL.ALBufferCallbackTypeSoft readCallback;

    readonly OpenALVoice voice;

    public OpenALStream(uint sourceID, VAPcmFormat format, int sampleRate)
    {
        queue = new(format);

        readCallback = (_, data, bytes) =>
        {
            queue.Read((byte*)data, bytes);
            return bytes;
        };

        var buffer = AL.GenBuffer();
        AL.BufferCallbackSOFT(buffer, OpenALBackend.ToAL(format), sampleRate, Marshal.GetFunctionPointerForDelegate(readCallback), IntPtr.Zero);

        var source = new OpenALSource(sourceID);
        source.SetBuffer(buffer);
        source.Play();

        voice = new(source, buffer);
    }

    public override VAVoice Voice => voice;

    public override void Enqueue(byte[] data, int offset, int length) => queue.Enqueue(data, offset, length);
}
