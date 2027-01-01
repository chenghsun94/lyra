// Each instance owns independent path scheduling state (LRM 30.5).
module Buffer(input wire a, output wire y);
  assign y = a;
  specify
    (a => y) = 3;
  endspecify
endmodule

module Top;
  logic a0, a1;
  wire y0, y1;
  bit saw_y0, saw_y1;
  Buffer first(.a(a0), .y(y0));
  Buffer second(.a(a1), .y(y1));

  always @(posedge y0) begin
    $display("TRACE first time=%0t y0=%b", $time, y0);
    if ($time != 8) $fatal(1, "first instance changed at %0t", $time);
    saw_y0 = 1'b1;
  end
  always @(posedge y1) begin
    $display("TRACE second time=%0t y1=%b", $time, y1);
    if ($time != 13) $fatal(1, "second instance changed at %0t", $time);
    saw_y1 = 1'b1;
  end

  initial begin
    a0 = 1'b0;
    a1 = 1'b0;
    #5 a0 = 1'b1;
    #5 a1 = 1'b1;
    #5;
    if (!saw_y0 || !saw_y1) $fatal(1, "an instance missed its path event");
    $display("All checks passed");
  end
endmodule
