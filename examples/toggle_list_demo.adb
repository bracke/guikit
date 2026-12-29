with Demo_Window;
with Ada.Command_Line;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Interfaces;
with Glfw.Input.Keys.Codes;
with Glfw.Input.Mouse;
with Glfw.Windows;
with Guikit.Draw;
with Guikit.Fonts;
with Guikit.Input.Pending;
with Guikit.Text;
with Guikit.Toggle_List;
with Guikit.Vulkan;
with Guikit.Widgets;

procedure Toggle_List_Demo is
   use Ada.Strings.Unbounded;
   use Guikit.Draw;
   use Guikit.Input;
   use Guikit.Toggle_List;
   use Guikit.Vulkan;
   use type Glfw.Input.Mouse.Button;
   use type Interfaces.Unsigned_32;

   Smoke : constant Boolean := Ada.Command_Line.Argument_Count = 1
     and then Ada.Command_Line.Argument (1) = "--smoke";
   use Demo_Window;
   Vk : Vulkan_Renderer;
   Font : Guikit.Text.Renderer;
   List : List_State := Create (Box_Size => 22, Spacing => 18);
   Enabled : Boolean := True;
   W, H, WW, WH : Glfw.Size;
   MX, MY : Integer;

   function Truncate (Value : Glfw.Input.Mouse.Coordinate) return Integer is
     (Integer (Glfw.Input.Mouse.Coordinate'Truncation (Value)));

   function Pixel (Value : Integer; Frame, Logical : Glfw.Size) return Integer is
     (if Value < 0 or else Natural (Logical) = 0 then -1
      else Integer (Long_Long_Integer (Value) * Long_Long_Integer (Frame) / Long_Long_Integer (Logical)));

   procedure Draw is
      R : Rectangle_Command_Vectors.Vector;
      T : aliased Text_Command_Vectors.Vector;
      Tips : aliased Tooltip_Command_Vectors.Vector;
      Nodes : Accessibility_Node_Vectors.Vector;
      Metrics : constant Layout_Metrics :=
        (Width => Natural (W), Height => Natural (H), Line_Height => 20, others => 0);
      Batch : Submission_Batch;
      Result : Vulkan_Status;

      procedure Caption (Y : Natural; S : String; Color : Render_Color := Text_Color) is
      begin
         T.Append (Text_Command'(X => 32, Y => Y, Width => 546, Height => 20,
                                 Text => To_Unbounded_String (S), Color => Color, others => <>));
      end Caption;
   begin
      Ensure_Ready (Vk, Window, Metrics.Width, Metrics.Height);
      if not Swapchain_Ready (Vk) then
         raise Program_Error with Status (Vk)'Image;
      end if;
      R.Append (Rectangle_Command'(0, 0, Metrics.Width, Metrics.Height, Main_Color));
      Caption (24, "Notification channels");
      Build_Frame (List, 32, 68, Metrics.Width, Metrics.Height, R, Nodes,
                   Hover_X => MX, Hover_Y => MY, Text => T'Access, Tooltips => Tips'Access);
      for Tip of Tips loop
         if MX in Tip.X .. Tip.X + Tip.Width - 1 and then MY in Tip.Y .. Tip.Y + Tip.Height - 1 then
            Guikit.Widgets.Draw_Tooltip
              (R, T, Metrics.Width, Metrics.Height, 32, 100, 440, 32, 38, 106, 428, 20, Tip.Text, False);
         end if;
      end loop;
      Caption (148, "Arrows move focus    Space toggles    Esc closes", Muted_Text_Color);
      Caption (176, (if Enabled then "D disables the row" else "D enables the row"), Muted_Text_Color);
      Batch := Build_Submission
        (R, Triangle_Command_Vectors.Empty_Vector, Icon_Command_Vectors.Empty_Vector,
         Rectangle_Command_Vectors.Empty_Vector, Metrics, Theme_Dark,
         Guikit.Text.Build_Glyphs (Font, T, Text_Command_Vectors.Empty_Vector));
      Result := Present_Frame (Vk, Batch, Metrics.Width, Metrics.Height);
      if Result /= Vulkan_Presented then
         raise Program_Error with Result'Image;
      end if;
   end Draw;

   procedure Run is
      E : Pending.Event;
      Taken : Boolean;
      Before : Interfaces.Unsigned_32;
      Key : Key_Code;
   begin
      Set_Label (List, 1, "Email", "Send an email digest");
      Set_Label (List, 2, "Desktop", "Show desktop notifications");
      Set_Label (List, 3, "SMS", "SMS is unavailable");
      Set_Label (List, 4, "Sound", "Play a notification sound");
      Set_Checked (List, 2, True);
      Set_Enabled (List, 3, False);
      Set_Focus (List, True);
      Set_Readback_Enabled (Vk, Smoke);
      loop
         Poll_Events;
         exit when Glfw.Windows.Should_Close (Window);
         Glfw.Windows.Get_Framebuffer_Size (Window, W, H);
         Glfw.Windows.Get_Size (Window, WW, WH);
         MX := Pixel (Win.Mouse_X, W, WW);
         MY := Pixel (Win.Mouse_Y, H, WH);
         loop
            Win.Take (E, Taken);
            exit when not Taken;
            case E.Kind is
               when Pending.Key_Input =>
                  Key := Glfw.Input.Keys.Codes.To_Key_Code (E.Key);
                  if Key = Key_Escape then
                     return;
                  elsif Key = Key_D and then not E.Repeat then
                     Enabled := not Enabled;
                     Set_Enabled (List, Enabled);
                     Set_Focus (List, Enabled);
                  elsif not (E.Repeat and then Key = Key_Space)
                    and then Handle_Key (List, Key, Glfw.Input.Keys.Codes.To_Modifiers (E.Modifiers))
                  then
                     Win.Mark_Dirty;
                  end if;
               when Pending.Button_Input =>
                  if E.Pressed and then E.Button = Glfw.Input.Mouse.Left_Button
                    and then Click (List, Pixel (Truncate (E.X), W, WW), Pixel (Truncate (E.Y), H, WH)) /= 0
                  then
                     Win.Mark_Dirty;
                  end if;
               when others => null;
            end case;
         end loop;
         if Natural (W) > 0 and then Natural (H) > 0 and then (Win.Dirty or else Smoke) then
            Draw;
            Win.Clear_Dirty;
            if Smoke then
               Settle_Readback (Vk);
               Before := Readback_Pixel (Vk, 36, 72);
               if Click (List, 36, 72) /= 1 then
                  raise Program_Error with "first checkbox missed";
               end if;
               Draw;
               Settle_Readback (Vk);
               if Readback_Pixel (Vk, 36, 72) = Before then
                  raise Program_Error with "checkbox fill did not change";
               end if;
               Ada.Text_IO.Put_Line ("Toggle list framebuffer check passed");
               return;
            end if;
         end if;
         Wait_For_Events (0.25);
      end loop;
   end Run;
begin
   if Guikit.Text.Initialize (Font, Guikit.Fonts.Default_Font_Path, Guikit.Text.Font_Path_Vectors.Empty_Vector)
     /= Text_Render_Success
   then
      raise Program_Error with "cannot load demo font";
   end if;
   Glfw.Init;
   Configure_Window_Hints (Resizable => False);
   Glfw.Windows.Init (Window, 600, 224, "GuiKit Toggle List");
   Glfw.Windows.Enable_Callback (Window, Glfw.Windows.Callbacks.Key);
   Glfw.Windows.Enable_Callback (Window, Glfw.Windows.Callbacks.Mouse_Button);
   Glfw.Windows.Enable_Callback (Window, Glfw.Windows.Callbacks.Mouse_Position);
   Glfw.Windows.Enable_Callback (Window, Glfw.Windows.Callbacks.Mouse_Enter);
   Glfw.Windows.Show (Window);
   Run;
   Shutdown (Vk);
   Glfw.Shutdown;
end Toggle_List_Demo;
