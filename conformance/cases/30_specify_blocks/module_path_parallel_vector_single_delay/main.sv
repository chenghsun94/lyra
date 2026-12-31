// Each bit of an equal-width parallel path has its own transition schedule
// (LRM 30.4.5, 30.5.1). Changes one time unit apart must not cancel each other.
module Buffer(input wire [3:0] a, output wire [3:0] y);
  assign y = a;
  specify
    (a => y) = 4;
  endspecify
endmodule

module Top;
  logic [3:0] a;
  wire [3:0] y;
  int trace_count = 0;
  Buffer b(.a(a), .y(y));

  always @(y) begin
    $display("TRACE time=%0t y=%b", $time, y);
    case ($time)
      4: if (y !== 4'b0000) $fatal(1, "trace at 4: %b", y);
      14: if (y !== 4'b0001) $fatal(1, "trace at 14: %b", y);
      15: if (y !== 4'b0011) $fatal(1, "trace at 15: %b", y);
      16: if (y !== 4'b0111) $fatal(1, "trace at 16: %b", y);
      17: if (y !== 4'b1111) $fatal(1, "trace at 17: %b", y);
      default: $fatal(1, "unexpected y event at %0t: %b", $time, y);
    endcase
    trace_count++;
  end

  initial begin
    a = 4'b0000;
    #10 a = 4'b0001;
    #1 a = 4'b0011;
    #1 a = 4'b0111;
    #1 a = 4'b1111;
    #5;
    if (trace_count != 5) $fatal(1, "got %0d output traces", trace_count);
    $display("All checks passed");
  end
endmodule
