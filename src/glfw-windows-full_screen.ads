--  Full screen for a GLFW window: the window covers the monitor it is on,
--  with no frame, and gets its old place back after. The binding has no
--  call for it (glfwSetWindowMonitor).
package Glfw.Windows.Full_Screen is

   --  Where a window was before it went full screen, to put it back.
   --
   --  @field X Left edge in screen coordinates.
   --  @field Y Top edge in screen coordinates.
   --  @field Width Width in screen coordinates.
   --  @field Height Height in screen coordinates.
   type Windowed_Place is record
      X      : Integer := 0;
      Y      : Integer := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  Check whether the window is attached to a monitor in full-screen mode.
   --
   --  @param Window GLFW window to inspect.
   --  @return True when the window covers a monitor.
   function Is_Full_Screen (Window : not null access Glfw.Windows.Window) return Boolean;

   --  Make the window cover the monitor its middle is on (the primary one
   --  when that cannot be told, as on Wayland, where a window does not
   --  know its place), at that monitor's own resolution.
   --
   --  @param Window GLFW window to make full screen.
   --  @param Saved Where it was, for Leave.
   procedure Enter (Window : not null access Glfw.Windows.Window; Saved : out Windowed_Place);

   --  Put a full-screen window back where it was.
   --
   --  @param Window GLFW window to restore.
   --  @param Saved Where it was, as Enter gave it.
   procedure Leave (Window : not null access Glfw.Windows.Window; Saved : Windowed_Place);

end Glfw.Windows.Full_Screen;
