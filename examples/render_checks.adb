with Ada.Text_IO;
with Demo_Window;
with Glfw.Windows;
with Guikit.Draw;
with Guikit.Shared_Bytes;
with Guikit.Vulkan;
with Interfaces;

--  Run on a real or virtual display. Compare pixels within one swapchain so
--  the checks do not depend on channel order or the host's colour format.
procedure Render_Checks is
   use Demo_Window;
   use Guikit.Draw;
   use Guikit.Vulkan;
   use type Interfaces.Unsigned_32;
   Vk : Vulkan_Renderer;
   W, H : Glfw.Size;
   Transfers : Natural;

   function Solid (Red : Interfaces.Unsigned_8) return Image_Quad is
      procedure Fill (Data : out Guikit.Shared_Bytes.Byte_Buffer) is
      begin
         Data := [Red, 0, 0, 255];
      end Fill;
   begin
      return (Guikit.Shared_Bytes.Create (4, Fill'Access), 1, 1, (8, 8, 40, 40), (0, 0, 100, 100));
   end Solid;

   Red : constant Image_Quad := Solid (255);
   Black : constant Image_Quad := Solid (0);

   procedure Frame (Image : Image_Quad; Covered : Boolean) is
      Text : Text_Render_Result;
      Overlay : Rectangle_Command_Vectors.Vector;
      Batch : Submission_Batch;
      Result : Vulkan_Status;
   begin
      Glfw.Windows.Get_Framebuffer_Size (Window, W, H);
      Ensure_Ready (Vk, Window, Natural (W), Natural (H));
      if not Swapchain_Ready (Vk) then
         raise Program_Error with Status (Vk)'Image;
      end if;
      --  Supply a colour glyph directly so no particular emoji font is needed.
      Text.Colour_Icons.Append
        (Icon_Command'(X => 64, Y => 8, Size => 40, Thumbnail_Width => 1, Thumbnail_Height => 1,
                       Thumbnail_Pixels => Red.Pixels, Overlay => True, Glyph_Level => 1, others => <>));
      Text.Overlay_Levels.Append (Overlay_Level'(others => 0));
      if Covered then
         Overlay.Append (Rectangle_Command'(64, 8, 40, 40, Main_Color));
      end if;
      Batch := Build_Submission
        ([Rectangle_Command'(0, 0, Natural (W), Natural (H), Main_Color)], [], [], Overlay,
         (Width => Natural (W), Height => Natural (H), others => <>), Theme_Dark, Text, Dynamic => Image);
      Result := Present_Frame (Vk, Batch, Natural (W), Natural (H));
      if Result /= Vulkan_Presented then
         raise Program_Error with Result'Image;
      end if;
      Settle_Readback (Vk);
      if not Diagnostics (Vk).Framebuffer_Readback_Ready then
         raise Program_Error with "no framebuffer readback";
      end if;
   end Frame;

   function Pixel (X : Natural) return Interfaces.Unsigned_32 is (Readback_Pixel (Vk, X, 24));

   procedure Check is
      Original : Interfaces.Unsigned_32;
      Old_Width : Glfw.Size;
   begin
      Set_Readback_Enabled (Vk, True);
      Frame (Red, False);
      Original := Pixel (24);
      if Original = Pixel (120) or else Pixel (80) /= Original then
         raise Program_Error with "dynamic and glyph quads should both be red";
      end if;
      Transfers := Atlas_Transfer_Count (Vk);
      Frame (Red, True);
      if Pixel (80) /= Pixel (120) or else Atlas_Transfer_Count (Vk) /= Transfers then
         raise Program_Error with "upper overlay or unchanged texture reuse failed";
      end if;
      Frame (Black, False);
      if Pixel (24) = Original or else Pixel (80) /= Original then
         raise Program_Error with "dynamic texture replacement affected the icon atlas";
      end if;
      Frame (No_Dynamic_Image, False);
      if Pixel (24) /= Pixel (120) then
         raise Program_Error with "dynamic texture still visible";
      end if;
      Old_Width := W;
      Glfw.Windows.Set_Size (Window, 400, 260);
      for Attempt in 1 .. 100 loop
         Wait_For_Events (0.02);
         Glfw.Windows.Get_Framebuffer_Size (Window, W, H);
         exit when Natural (W) /= Natural (Old_Width) and then Natural (W) > 0;
      end loop;
      Frame (Red, False);
      if Frame_Width (Vk) = Natural (Old_Width) or else Frame_Width (Vk) /= Natural (W)
        or else Pixel (24) /= Original or else Pixel (80) /= Original
      then
         raise Program_Error with "swapchain resize or texture recreation failed";
      end if;
   end Check;
begin
   Glfw.Init;
   Configure_Window_Hints;
   Glfw.Windows.Init (Window, 320, 200, "GuiKit render checks");
   Glfw.Windows.Show (Window);
   Poll_Events;
   begin
      Check;
   exception
      when others =>
         Shutdown (Vk);
         Glfw.Shutdown;
         raise;
   end;
   Shutdown (Vk);
   Glfw.Shutdown;
   Ada.Text_IO.Put_Line ("Framebuffer, overlay, dynamic texture and resize checks passed");
end Render_Checks;
