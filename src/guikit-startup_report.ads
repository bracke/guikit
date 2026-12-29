with Guikit.Vulkan;

package Guikit.Startup_Report is
   --  A report, in the application's error log, of a start-up that went wrong
   --  without failing: a window that takes long to draw its first frame, or
   --  draws none at all. Nothing raises and nothing is shown, so without it the
   --  user sees only a slow or blank window and the log stays empty.
   --
   --  The application marks the phases of its start-up (Mark) and hands over
   --  each frame's outcome (Frame). When the first frame comes later than
   --  Slow_Seconds after the program started, or has not come Stalled_Seconds
   --  after the first try, Error_Log gets the phases with their times, the
   --  frame outcomes so far and the renderer's state. A start-up that draws
   --  in time writes nothing. One report each, per run.
   --
   --  It also checks the first window's picture once: the frame after the
   --  first is read back from the GPU, and when it holds nothing but one
   --  colour the log gets what was drawn, how, and what came back. A window
   --  that opens on time but stays empty says nothing otherwise either.

   --  A first frame later than this, in seconds after start, is reported.
   Slow_Seconds : constant := 5.0;

   --  No frame this long, in seconds after the first try, is reported.
   Stalled_Seconds : constant := 10.0;

   --  Note that start-up reached Phase now.
   --
   --  @param Phase What has just been done, such as "fonts loaded".
   procedure Mark (Phase : String);

   --  Note one frame's outcome; report when it is due. The first call turns
   --  read-back on for Renderer's next frame and a later one turns it off
   --  again, once the picture is checked.
   --
   --  @param Renderer The window's renderer, after Present_Frame.
   --  @param Status What Present_Frame returned.
   procedure Frame
     (Renderer : in out Guikit.Vulkan.Vulkan_Renderer;
      Status   : Guikit.Vulkan.Vulkan_Status);

   --  Summarize renderer startup and frame diagnostics for a log entry.
   --
   --  @param Renderer The renderer to describe.
   --  @return The renderer's state on one line: its device, the last
   --  outcome and Vulkan result, the frame size and the frames counted.
   function Describe (Renderer : Guikit.Vulkan.Vulkan_Renderer) return String;

end Guikit.Startup_Report;
