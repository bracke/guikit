--  Bringing a GLFW window to the front: what an application asks when the
--  user calls for a window it already has open (a settings window, say)
--  rather than opening a second one.
package Glfw.Windows.Focusing is

   --  Ask the window system to bring the window to the front and give it
   --  the keyboard. A window system may only draw attention to it instead
   --  (Wayland does not let a window take the focus).
   --
   --  @param Window GLFW window to bring forward.
   procedure Request (Window : not null access Glfw.Windows.Window);

end Glfw.Windows.Focusing;
