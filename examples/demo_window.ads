with Guikit.Input.Pending;
with Glfw.Windows;

package Demo_Window is
   --  GLFW retains the window reference for the lifetime of the demo.

   --  Reference to the demo window that owns the input queue.
   type Window_Access is access all Guikit.Input.Pending.Pending_Window;

   --  Window retained while GLFW dispatches callbacks.
   Win : constant Window_Access := new Guikit.Input.Pending.Pending_Window;

   --  GLFW view of Win used for drawing and event handling.
   Window : constant Glfw.Windows.Window_Reference := Glfw.Windows.Window_Reference (Win);
end Demo_Window;
