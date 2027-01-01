// The path times the resolved output-port value even when the functional
// driver inverts its input (LRM 30.4.2, 30.5.1).
module Inverter(input wire a, output wire y);
  assign y = ~a;
  specify
    (a => y) = 3;
  endspecify
endmodule

module Top;
  logic a;
  wire y;
  int trace_count = 0;
  Inverter dut(.a(a), .y(y));

  always @(y) begin
    $display("TRACE time=%0t y=%b", $time, y);
    if (trace_count == 0 && ($time != 3 || y !== 1'b1))
      $fatal(1, "initial inverted output trace at %0t: %b", $time, y);
    if (trace_count == 1 && ($time != 8 || y !== 1'b0))
      $fatal(1, "inverted output trace at %0t: %b", $time, y);
    if (trace_count > 1) $fatal(1, "unexpected output event");
    trace_count++;
  end

  initial begin
    a = 1'b0;
    #5 a = 1'b1;
    #5;
    if (trace_count != 2) $fatal(1, "got %0d output traces", trace_count);
    $display("All checks passed");
  end
endmodule
